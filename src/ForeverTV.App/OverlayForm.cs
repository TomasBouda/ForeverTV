using System.Drawing;
using System.Runtime.InteropServices;
using System.Text.Json;
using ForeverTV.Core;
using System.Windows.Forms;
using Microsoft.Web.WebView2.Core;
using Microsoft.Web.WebView2.WinForms;

namespace ForeverTV.App;

/// <summary>
/// The window over the game: always on top, never takes focus, lets every click through and is left out of screen
/// captures so that it cannot hide the markers from the tracker while it lags behind a drag.
/// </summary>
internal sealed class OverlayForm : Form
{
    private const int WS_EX_TRANSPARENT = 0x00000020;
    private const int WS_EX_TOOLWINDOW = 0x00000080;
    private const int WS_EX_LAYERED = 0x00080000;
    private const int WS_EX_NOACTIVATE = 0x08000000;
    private const uint LWA_ALPHA = 0x2;
    private const uint WDA_EXCLUDEFROMCAPTURE = 0x11;
    private const uint SWP_NOACTIVATE = 0x0010;
    private const uint SWP_NOZORDER = 0x0004;
    private const uint SWP_SHOWWINDOW = 0x0040;
    private const uint SWP_NOMOVE = 0x0002;
    private const uint SWP_NOSIZE = 0x0001;
    private const uint GW_HWNDPREV = 3;
    private static readonly nint HWND_TOP = 0;
    private static readonly nint HWND_TOPMOST = -1;
    private static readonly nint HWND_NOTOPMOST = -2;

    private const string Origin = "https://forevertv.local";

    private bool _muted;
    private bool _subtitles;
    private string? _notice;
    private readonly System.Windows.Forms.Timer _repaint = new() { Interval = 50 };
    private string _stats = "";
    private bool _playing = true;
    private WebView2? _view;
    private Task? _starting;
    private bool _pageReady;
    private int? _volume;
    private VideoRequest? _current;
    private int _sweep;
    private bool _topmost;

    public OverlayForm(bool muted, bool subtitles)
    {
        _muted = muted;
        _subtitles = subtitles;
        FormBorderStyle = FormBorderStyle.None;
        ShowInTaskbar = false;
        StartPosition = FormStartPosition.Manual;
        BackColor = Color.FromArgb(16, 40, 60);
        DoubleBuffered = true;
        Bounds = new Rectangle(-4000, -4000, 640, 360);
        _repaint.Tick += (_, _) =>
        {
            if (_playing) _sweep = (_sweep + 8) % Math.Max(1, ClientSize.Width);
            Invalidate();
        };
    }

    protected override bool ShowWithoutActivation => true;

    protected override CreateParams CreateParams
    {
        get
        {
            var parameters = base.CreateParams;
            parameters.ExStyle |= WS_EX_TRANSPARENT | WS_EX_TOOLWINDOW | WS_EX_LAYERED | WS_EX_NOACTIVATE;
            return parameters;
        }
    }

    public string CaptureExclusion { get; private set; } = "not set";

    /// <summary>Lines for the log: how the video start went.</summary>
    public event Action<string>? Status;

    protected override void OnHandleCreated(EventArgs e)
    {
        base.OnHandleCreated(e);
        SetLayeredWindowAttributes(Handle, 0, 255, LWA_ALPHA);
        var excluded = SetWindowDisplayAffinity(Handle, WDA_EXCLUDEFROMCAPTURE);
        CaptureExclusion = excluded ? "on" : $"failed, Win32 error {Marshal.GetLastWin32Error()}";
    }

    protected override void OnShown(EventArgs e)
    {
        base.OnShown(e);
        _repaint.Start();
    }

    /// <summary>The video playing now, if any.</summary>
    public VideoRequest? Current => _current;

    public bool Playing => _playing && _current is not null;

    public bool Muted => _muted;

    /// <summary>The player page reports the title of the video once it is known: video id, title.</summary>
    public event Action<string, string>? TitleChanged;

    /// <summary>YouTube refused the video (code 2, 5, 100, 101 or 150).</summary>
    public event Action<int>? PlayerError;

    /// <summary>Loads a video, playing or paused, starting the browser on first use. Later calls only swap the video.</summary>
    public async void Play(VideoRequest request, bool playing)
    {
        _current = request;
        _playing = playing;
        try
        {
            _starting ??= StartPlayer();
            await _starting;
            LoadCurrent();
        }
        catch (Exception exception)
        {
            // Keep tracking with the test picture, so a video problem does not end the app.
            Status?.Invoke($"Video failed to start: {exception.GetType().Name}: {exception.Message}");
            _stats = "Video failed to start, see the log.";
            _starting = null;
        }
    }

    public void SetMuted(bool muted)
    {
        _muted = muted;
        if (_pageReady && _view?.CoreWebView2 is { } core) _ = core.ExecuteScriptAsync(muted ? "command('mute')" : "command('unMute')");
    }

    /// <summary>Shows or hides YouTube's subtitles in the current and later videos.</summary>
    public void SetSubtitles(bool subtitles)
    {
        _subtitles = subtitles;
        if (_pageReady && _view?.CoreWebView2 is { } core) _ = core.ExecuteScriptAsync($"setCaptions({(subtitles ? "true" : "false")})");
    }

    /// <summary>A line shown over the video (and the test picture) until cleared with null: a version mismatch (ADR 0016).</summary>
    public void SetNotice(string? notice)
    {
        _notice = notice;
        Invalidate();
        ApplyNotice();
    }

    private void ApplyNotice()
    {
        if (_pageReady && _view?.CoreWebView2 is { } core) _ = core.ExecuteScriptAsync($"setNotice({JsonSerializer.Serialize(_notice)})");
    }

    /// <summary>
    /// The YouTube player volume, 0 to 100. Kept across videos; the page applies it whenever it sends play or pause.
    /// With <paramref name="show"/> the page shows the VOL bar over the video for 2 s.
    /// </summary>
    public void SetVolume(int volume, bool show)
    {
        _volume = Math.Clamp(volume, 0, 100);
        if (_pageReady && _view?.CoreWebView2 is { } core)
            _ = core.ExecuteScriptAsync($"setVolume({_volume}, {(show ? "true" : "false")})");
    }

    /// <summary>Skips forward, or back when negative, and shows the skip and the new time over the video for 2 s.</summary>
    public void Skip(int seconds)
    {
        if (_pageReady && _current is not null && _view?.CoreWebView2 is { } core) _ = core.ExecuteScriptAsync($"skip({seconds})");
    }

    private void LoadCurrent()
    {
        if (!_pageReady || _current is null || _view?.CoreWebView2 is not { } core) return;
        var url = _current.EmbedUrl(Origin, _muted, _subtitles);
        Status?.Invoke($"Loading video {_current.VideoId} at {_current.StartSeconds} s");
        if (_volume is { } volume) _ = core.ExecuteScriptAsync($"setVolume({volume}, false)");
        _ = core.ExecuteScriptAsync($"setCaptions({(_subtitles ? "true" : "false")})");
        ApplyNotice();
        _ = core.ExecuteScriptAsync($"loadVideo({JsonSerializer.Serialize(url)}, {(_playing ? "true" : "false")})");
    }

    /// <summary>
    /// Moves the window and shows it, without touching focus. Screen coordinates, physical pixels. While the game is
    /// the active window the video is topmost; otherwise it sits directly above the game in the z-order, so it stays
    /// visible next to other windows (a browser on another monitor) and windows over the game cover it too (ADR 0008).
    /// </summary>
    public void Place(Rectangle bounds, nint game, bool gameActive)
    {
        nint? after;
        if (gameActive)
        {
            after = HWND_TOPMOST;
        }
        else
        {
            if (_topmost) SetWindowPos(Handle, HWND_NOTOPMOST, 0, 0, 0, 0, SWP_NOMOVE | SWP_NOSIZE | SWP_NOACTIVATE);
            var above = GetWindow(game, GW_HWNDPREV);
            after = above == Handle ? null : above == 0 ? HWND_TOP : above;
        }
        _topmost = gameActive;
        var flags = SWP_NOACTIVATE | SWP_SHOWWINDOW | (after is null ? SWP_NOZORDER : 0);
        SetWindowPos(Handle, after ?? 0, bounds.X, bounds.Y, bounds.Width, bounds.Height, flags);
    }

    /// <summary>Parks the window off the screen. Hiding it could stop the page, and the video pause comes later.</summary>
    public void Park()
    {
        SetWindowPos(Handle, 0, -4000, -4000, Width, Height, SWP_NOACTIVATE | SWP_NOZORDER);
    }

    public void SetStats(string stats) => _stats = stats;

    /// <summary>Plays or pauses the video (the test picture stops its sweep).</summary>
    public void SetPlaying(bool playing)
    {
        _playing = playing;
        Invalidate();
        ApplyPlaying();
    }

    private void ApplyPlaying()
    {
        if (_pageReady && _view?.CoreWebView2 is { } core) _ = core.ExecuteScriptAsync(_playing ? "setPlaying(true)" : "setPlaying(false)");
    }

    protected override void OnPaint(PaintEventArgs e)
    {
        base.OnPaint(e);
        using var bar = new SolidBrush(Color.FromArgb(90, 200, 250));
        e.Graphics.FillRectangle(bar, _sweep, 0, 8, ClientSize.Height);
        using var font = new Font("Consolas", 11f);
        var heading = _current is null
            ? "Gazzik's TV - no video yet\nTray icon: Paste YouTube link, or Play in WoW in the browser."
            : "Gazzik's TV" + (_playing ? "" : " - PAUSED");
        e.Graphics.DrawString(heading + "\n" + _stats, font, Brushes.White, 12, 12);
        if (_notice is not null)
        {
            using var noticeBrush = new SolidBrush(Color.FromArgb(255, 200, 80));
            e.Graphics.DrawString(_notice, font, noticeBrush, new RectangleF(12, ClientSize.Height - 60, ClientSize.Width - 24, 50));
        }
    }

    private async Task StartPlayer()
    {
        var dataFolder = Path.Combine(AppContext.BaseDirectory, "WebView2");
        var pageFolder = Path.Combine(dataFolder, "page");
        Directory.CreateDirectory(pageFolder);
        await File.WriteAllTextAsync(Path.Combine(pageFolder, "player.html"), PlayerPage);

        var options = new CoreWebView2EnvironmentOptions("--autoplay-policy=no-user-gesture-required");
        Status?.Invoke("Creating the WebView2 environment");
        var environment = await CoreWebView2Environment.CreateAsync(null, dataFolder, options);
        var view = await CreateView(environment);
        _view = view;
        Status?.Invoke($"WebView2 runtime {environment.BrowserVersionString} ready");
        var loaded = new TaskCompletionSource();
        view.CoreWebView2.NavigationCompleted += (_, args) =>
        {
            Status?.Invoke($"Player page: success {args.IsSuccess}, status {args.HttpStatusCode}, error {args.WebErrorStatus}");
            _pageReady = args.IsSuccess;
            loaded.TrySetResult();
        };
        view.CoreWebView2.WebMessageReceived += (_, args) => OnPageMessage(args.TryGetWebMessageAsString());
        view.CoreWebView2.SetVirtualHostNameToFolderMapping("forevertv.local", pageFolder, CoreWebView2HostResourceAccessKind.Allow);
        view.CoreWebView2.Navigate(Origin + "/player.html");
        await loaded.Task;
        _repaint.Stop();
    }

    private void OnPageMessage(string message)
    {
        try
        {
            using var document = JsonDocument.Parse(message);
            var root = document.RootElement;
            var kind = root.GetProperty("kind").GetString();
            if (kind == "state")
            {
                Status?.Invoke("Player state: " + root.GetProperty("value").GetString());
            }
            else if (kind == "title" && _current is { } current && root.GetProperty("value").GetString() is { Length: > 0 } title)
            {
                TitleChanged?.Invoke(current.VideoId, title);
            }
            else if (kind == "error" && root.GetProperty("value").TryGetInt32(out var code))
            {
                Status?.Invoke($"Player error {code}");
                PlayerError?.Invoke(code);
            }
        }
        catch (Exception exception) when (exception is JsonException or KeyNotFoundException or InvalidOperationException)
        {
            Status?.Invoke("Page: " + message);
        }
    }

    /// <summary>
    /// Closing the console kills this app, and the old browser processes hold the profile for some seconds after that.
    /// </summary>
    private async Task<WebView2> CreateView(CoreWebView2Environment environment)
    {
        const int profileInUse = unchecked((int)0x800700AA);
        for (var attempt = 1; ; attempt++)
        {
            var view = new WebView2 { Dock = DockStyle.Fill };
            Controls.Add(view);
            try
            {
                await view.EnsureCoreWebView2Async(environment);
                return view;
            }
            catch (COMException exception) when (exception.HResult == profileInUse && attempt < 15)
            {
                Status?.Invoke($"Browser profile still in use, try {attempt}");
                Controls.Remove(view);
                view.Dispose();
                await Task.Delay(2000);
            }
        }
    }

    // The app calls loadVideo, setPlaying, setVolume, setCaptions, skip, setNotice and command. The player ignores commands until it is ready, so the wanted
    // state is sent again for a few seconds after the iframe loads and after every change.
    private const string PlayerPage = """
        <!DOCTYPE html>
        <html><head><meta charset="utf-8"><meta name="referrer" content="strict-origin-when-cross-origin">
        <style>html,body{margin:0;height:100%;background:#000;overflow:hidden}iframe{border:0;width:100%;height:100%}
        #osd{position:fixed;left:50%;bottom:8%;transform:translateX(-50%);display:none;align-items:center;gap:4px;
          padding:6px 10px;background:rgba(3,8,5,.82);border-radius:4px;pointer-events:none;
          font:bold 15px Consolas,monospace;color:#38ff7a;text-shadow:0 0 6px rgba(56,255,122,.7)}
        #osd i{width:9px;height:16px;background:rgba(77,191,115,.18)}
        #osd i.on{background:#4dbf73;box-shadow:0 0 5px rgba(77,191,115,.8)}
        #skip{position:fixed;left:50%;bottom:8%;transform:translateX(-50%);display:none;white-space:pre;
          padding:6px 10px;background:rgba(3,8,5,.82);border-radius:4px;pointer-events:none;
          font:bold 15px Consolas,monospace;color:#38ff7a;text-shadow:0 0 6px rgba(56,255,122,.7)}
        #notice{position:fixed;left:0;right:0;top:0;display:none;padding:8px 12px;background:rgba(40,20,0,.88);
          font:bold 14px Consolas,monospace;color:#ffc850;text-align:center;pointer-events:none}</style>
        </head><body>
        <iframe id="player" allow="autoplay; encrypted-media" referrerpolicy="strict-origin-when-cross-origin"></iframe>
        <div id="notice"></div>
        <div id="skip"></div>
        <div id="osd">VOL&nbsp;<i></i><i></i><i></i><i></i><i></i><i></i><i></i><i></i><i></i><i></i></div>
        <script>
        let wanted = true, wantedVolume = null, wantedCaptions = false, lastState = null, lastTitle = null;
        const player = document.getElementById('player');
        const report = (kind, value) => window.chrome.webview.postMessage(JSON.stringify({ kind, value }));
        function command(func, args) {
          if (player.src && player.contentWindow) player.contentWindow.postMessage(JSON.stringify({ event: 'command', func, args: args || [] }), '*');
        }
        function send() {
          command(wanted ? 'playVideo' : 'pauseVideo');
          if (wantedVolume !== null) command('setVolume', [wantedVolume]);
          applyCaptions();
        }
        // cc_load_policy=0 is only a hint: a video with forced or remembered captions loads the module anyway, often after
        // playback starts, so it is unloaded again whenever the player reports a module (onApiChange) or starts playing.
        function applyCaptions() { command(wantedCaptions ? 'loadModule' : 'unloadModule', ['captions']); }
        function setCaptions(on) { wantedCaptions = on; sendForAWhile(); }
        function sendForAWhile() { [0, 500, 1500, 3000].forEach(delay => setTimeout(send, delay)); }
        function setPlaying(playing) { wanted = playing; sendForAWhile(); }
        // The VOL bar of an old set's on-screen display: ten segments over the video for 2 s (ADR 0013).
        const osd = document.getElementById('osd');
        let osdTimer = null;
        function showVolume(volume) {
          const lit = Math.round(volume / 10);
          osd.querySelectorAll('i').forEach((segment, index) => segment.className = index < lit ? 'on' : '');
          osd.style.display = 'flex';
          skipBox.style.display = 'none';
          clearTimeout(osdTimer);
          osdTimer = setTimeout(() => osd.style.display = 'none', 2000);
        }
        function setVolume(volume, show) { wantedVolume = volume; sendForAWhile(); if (show) showVolume(volume); }
        // Skips (ADR 0018). The player reports its time only now and then, so the time since the last report is added, and
        // presses in quick succession count from the previous target, not from a report that is still on its way.
        const skipBox = document.getElementById('skip');
        let time = null, timeAt = 0, duration = 0, rate = 1, skipTarget = 0, skipSum = 0, skipAt = -1e9, skipTimer = null;
        const clock = s => {
          s = Math.floor(s);
          const pad = n => String(n).padStart(2, '0'), h = Math.floor(s / 3600), m = Math.floor(s / 60) % 60;
          return (h ? h + ':' + pad(m) : m) + ':' + pad(s % 60);
        };
        function skip(seconds) {
          if (time === null) return;
          const now = performance.now(), again = now - skipAt < 1500;
          const from = again ? skipTarget : time + (lastState === 1 ? (now - timeAt) / 1000 * rate : 0);
          skipTarget = Math.max(0, from + seconds);
          if (duration > 0) skipTarget = Math.min(skipTarget, Math.max(0, duration - 1));
          skipSum = again ? skipSum + seconds : seconds;
          skipAt = now;
          command('seekTo', [skipTarget, true]);
          sendForAWhile();
          const size = Math.abs(skipSum), amount = size < 60 ? size + ' s' : clock(size);
          skipBox.textContent = (skipSum < 0 ? '<< -' : '>> +') + amount + '   ' + clock(skipTarget) + (duration > 0 ? ' / ' + clock(duration) : '');
          skipBox.style.display = 'block';
          osd.style.display = 'none';
          clearTimeout(skipTimer);
          skipTimer = setTimeout(() => skipBox.style.display = 'none', 2000);
        }
        // A version mismatch between the addon and the app stays over the video until it is fixed (ADR 0016).
        function setNotice(text) {
          const notice = document.getElementById('notice');
          notice.textContent = text || '';
          notice.style.display = text ? 'block' : 'none';
        }
        function loadVideo(url, playing) { time = null; duration = 0; skipAt = -1e9; wanted = playing; lastState = null; lastTitle = null; player.src = url; }
        // Report state, title and errors to the app, so the log shows whether commands arrived.
        const names = { '-1': 'unstarted', '0': 'ended', '1': 'playing', '2': 'paused', '3': 'buffering', '5': 'cued' };
        window.addEventListener('message', event => {
          if (event.origin !== 'https://www.youtube.com') return;
          let data;
          try { data = JSON.parse(event.data); } catch { return; }
          if (data.event === 'onError') { report('error', data.info); return; }
          if (data.event === 'onApiChange') { applyCaptions(); return; }
          const info = data.info || {};
          if (typeof info.duration === 'number') duration = info.duration;
          if (typeof info.playbackRate === 'number') rate = info.playbackRate;
          if (typeof info.currentTime === 'number') { time = info.currentTime; timeAt = performance.now(); }
          if (typeof info.playerState === 'number' && info.playerState !== lastState) {
            lastState = info.playerState;
            if (info.playerState === 1) applyCaptions();
            report('state', names[info.playerState] || String(info.playerState));
          }
          const title = info.videoData && info.videoData.title;
          if (title && title !== lastTitle) { lastTitle = title; report('title', title); }
        });
        player.addEventListener('load', () => {
          if (!player.src) return;
          player.contentWindow.postMessage(JSON.stringify({ event: 'listening', id: 'player' }), '*');
          sendForAWhile();
        });
        </script>
        </body></html>
        """;

    protected override void OnFormClosed(FormClosedEventArgs e)
    {
        Status?.Invoke($"Window closed, reason {e.CloseReason}");
        base.OnFormClosed(e);
    }

    protected override void Dispose(bool disposing)
    {
        if (disposing) _repaint.Dispose();
        base.Dispose(disposing);
    }

    [DllImport("user32.dll", SetLastError = true)] private static extern bool SetLayeredWindowAttributes(nint window, uint key, byte alpha, uint flags);
    [DllImport("user32.dll", SetLastError = true)] private static extern bool SetWindowDisplayAffinity(nint window, uint affinity);
    [DllImport("user32.dll")] private static extern nint GetWindow(nint window, uint command);
    [DllImport("user32.dll", SetLastError = true)] private static extern bool SetWindowPos(nint window, nint after, int x, int y, int width, int height, uint flags);
}
