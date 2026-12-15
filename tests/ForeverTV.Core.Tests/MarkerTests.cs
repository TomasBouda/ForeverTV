using ForeverTV.Core;

namespace ForeverTV.Core.Tests;

public class MarkerTests
{
    private static readonly VideoRect Video = new(300, 200, 640, 360);

    private static List<MarkerHit> FindAll(FakeScreen screen) =>
        MarkerDetector.Find(screen.Capture(0, 0, screen.Width, screen.Height)!);

    [Fact]
    public void Finds_the_exact_rectangle_on_an_empty_screen()
    {
        var screen = new FakeScreen(1280, 720);
        screen.PaintFrame(Video);
        Assert.Equal(Video, VideoRect.FromMarkers(FindAll(screen)));
    }

    [Theory]
    [InlineData(1)]
    [InlineData(2)]
    [InlineData(3)]
    public void Finds_the_exact_rectangle_on_random_noise(int seed)
    {
        var screen = new FakeScreen(1280, 720);
        screen.Noise(seed);
        screen.PaintFrame(Video);
        Assert.Equal(Video, VideoRect.FromMarkers(FindAll(screen)));
    }

    [Theory]
    [InlineData(1)]
    [InlineData(2)]
    public void Random_noise_alone_finds_nothing(int seed)
    {
        var screen = new FakeScreen(1280, 720);
        screen.Noise(seed);
        Assert.Empty(FindAll(screen));
    }

    [Theory]
    [InlineData(true)]
    [InlineData(false)]
    public void Play_state_cell_is_read_and_makes_no_extra_marker(bool playing)
    {
        var screen = new FakeScreen(1280, 720);
        screen.PaintFrame(Video);
        screen.PaintPlayState(Video, playing);
        var hits = FindAll(screen);

        Assert.Equal(4, hits.Count);
        Assert.Equal(Video, VideoRect.FromMarkers(hits));
        var whole = screen.Capture(0, 0, screen.Width, screen.Height)!;
        Assert.Equal(playing, MarkerDetector.ReadPlaying(whole, hits.Single(h => h.Corner == Corner.TopLeft)));
    }

    [Fact]
    public void Tracker_reports_the_play_state_in_full_and_local_scans()
    {
        var screen = new FakeScreen(1280, 720);
        screen.PaintFrame(Video);
        screen.PaintPlayState(Video, true);
        long now = 0;
        var tracker = new MarkerTracker(screen, () => now);

        Assert.True(tracker.Tick(screen.Width, screen.Height).Playing);
        screen.PaintPlayState(Video, false);
        now += 33;
        var local = tracker.Tick(screen.Width, screen.Height);

        Assert.Equal(ScanKind.Local, local.Scan);
        Assert.False(local.Playing);
    }

    [Theory]
    [InlineData(0)]
    [InlineData(3)]
    [InlineData(10)]
    public void Volume_cell_is_read_and_makes_no_extra_marker(int step)
    {
        var screen = new FakeScreen(1280, 720);
        screen.PaintFrame(Video);
        screen.PaintPlayState(Video, true);
        screen.PaintVolume(Video, step);
        var hits = FindAll(screen);

        Assert.Equal(4, hits.Count);
        var whole = screen.Capture(0, 0, screen.Width, screen.Height)!;
        Assert.Equal(step, MarkerDetector.ReadVolume(whole, hits.Single(h => h.Corner == Corner.TopLeft)));
    }

    [Theory]
    [InlineData(1)]
    [InlineData(2)]
    [InlineData(10)]
    public void Protocol_cell_is_read_and_makes_no_extra_marker(int protocol)
    {
        var screen = new FakeScreen(1280, 720);
        screen.PaintFrame(Video);
        screen.PaintPlayState(Video, true);
        screen.PaintVolume(Video, 5);
        screen.PaintProtocol(Video, protocol);
        var hits = FindAll(screen);

        Assert.Equal(4, hits.Count);
        var whole = screen.Capture(0, 0, screen.Width, screen.Height)!;
        var topLeft = hits.Single(h => h.Corner == Corner.TopLeft);
        Assert.Equal(protocol, MarkerDetector.ReadProtocol(whole, topLeft));
        Assert.Equal(5, MarkerDetector.ReadVolume(whole, topLeft));
    }

    [Fact]
    public void Tracker_reports_the_protocol_and_unknown_without_the_cell()
    {
        var screen = new FakeScreen(1280, 720);
        screen.PaintFrame(Video);
        long now = 0;
        var tracker = new MarkerTracker(screen, () => now);

        Assert.Null(tracker.Tick(screen.Width, screen.Height).Protocol);
        screen.PaintProtocol(Video, Compatibility.AppProtocol);
        now += 33;
        Assert.Equal(Compatibility.AppProtocol, tracker.Tick(screen.Width, screen.Height).Protocol);
    }

    [Theory]
    [InlineData(true)]
    [InlineData(false)]
    public void Subtitles_cell_is_read_and_makes_no_extra_marker(bool on)
    {
        var screen = new FakeScreen(1280, 720);
        screen.PaintFrame(Video);
        screen.PaintPlayState(Video, true);
        screen.PaintVolume(Video, 5);
        screen.PaintProtocol(Video, Compatibility.AppProtocol);
        screen.PaintSubtitles(Video, on);
        long now = 0;
        var tracker = new MarkerTracker(screen, () => now);

        var result = tracker.Tick(screen.Width, screen.Height);

        Assert.NotNull(result.Rect);
        Assert.Equal(on, result.Subtitles);
        Assert.Equal(Compatibility.AppProtocol, result.Protocol);
        Assert.Equal(5, result.Volume);
    }

    [Fact]
    public void Subtitles_are_unknown_without_the_cell()
    {
        var screen = new FakeScreen(1280, 720);
        screen.PaintFrame(Video);
        screen.PaintProtocol(Video, Compatibility.AppProtocol);
        var tracker = new MarkerTracker(screen, () => 0);

        Assert.Null(tracker.Tick(screen.Width, screen.Height).Subtitles);
    }

    [Fact]
    public void Every_skip_total_is_read_and_makes_no_extra_marker()
    {
        for (var total = 0; total < MarkerDetector.SkipTotals; total++)
        {
            var screen = new FakeScreen(400, 300);
            var video = new VideoRect(40, 40, 240, 183);
            screen.PaintFrame(video);
            screen.PaintPlayState(video, total % 2 == 0);
            screen.PaintSubtitles(video, true);
            screen.PaintSkip(video, total);
            var result = new MarkerTracker(screen, () => 0).Tick(screen.Width, screen.Height);

            Assert.Equal(video, result.Rect);
            Assert.Equal(4, FindAll(screen).Count);
            Assert.Equal(total, result.Skip);
            Assert.Equal(true, result.Subtitles);
        }
    }

    [Fact]
    public void Skip_is_unknown_without_the_cell()
    {
        var screen = new FakeScreen(1280, 720);
        screen.PaintFrame(Video);
        Assert.Null(new MarkerTracker(screen, () => 0).Tick(screen.Width, screen.Height).Skip);
    }

    [Fact]
    public void Skips_follow_the_change_of_the_total_both_ways_round()
    {
        var skips = new SkipCounter();
        Assert.Equal(0, skips.Update(true, 5)); // The base.
        Assert.Equal(10, skips.Update(true, 6));
        Assert.Equal(0, skips.Update(true, null)); // One unreadable capture.
        Assert.Equal(-60, skips.Update(true, 0));
        Assert.Equal(-10, skips.Update(true, 63));
        Assert.Equal(60, skips.Update(true, 5));
        // A /reload hides the TV and starts the total at 0 again: not a skip.
        Assert.Equal(0, skips.Update(false, null));
        Assert.Equal(0, skips.Update(true, 0));
        Assert.Equal(10, skips.Update(true, 1));
    }

    [Theory]
    [InlineData(null, CompatibilityProblem.None)]
    [InlineData(0, CompatibilityProblem.AddonTooOld)]
    [InlineData(1, CompatibilityProblem.None)]
    [InlineData(2, CompatibilityProblem.None)]
    [InlineData(3, CompatibilityProblem.None)]
    [InlineData(4, CompatibilityProblem.AppTooOld)]
    public void Compatibility_compares_the_addon_protocol(int? addon, CompatibilityProblem expected)
    {
        Assert.Equal(expected, Compatibility.Check(addon));
        Assert.Equal(expected == CompatibilityProblem.None, Compatibility.Message(expected) is null);
    }

    [Fact]
    public void Tracker_reports_the_volume_in_local_scans_and_unknown_without_the_cell()
    {
        var screen = new FakeScreen(1280, 720);
        screen.PaintFrame(Video);
        screen.PaintPlayState(Video, true);
        long now = 0;
        var tracker = new MarkerTracker(screen, () => now);

        Assert.Null(tracker.Tick(screen.Width, screen.Height).Volume);
        screen.PaintVolume(Video, 7);
        now += 33;
        var local = tracker.Tick(screen.Width, screen.Height);

        Assert.Equal(ScanKind.Local, local.Scan);
        Assert.Equal(7, local.Volume);
    }

    [Fact]
    public void A_frame_without_a_play_state_cell_reports_unknown()
    {
        var screen = new FakeScreen(1280, 720);
        screen.PaintFrame(Video);
        var tracker = new MarkerTracker(screen, () => 0);
        Assert.Null(tracker.Tick(screen.Width, screen.Height).Playing);
    }

    [Fact]
    public void A_covered_corner_gives_no_rectangle()
    {
        var screen = new FakeScreen(1280, 720);
        screen.PaintFrame(Video);
        screen.Cover(Video.X, Video.Y + Video.Height);
        Assert.Null(VideoRect.FromMarkers(FindAll(screen)));
    }

    [Fact]
    public void A_stray_marker_elsewhere_does_not_make_a_skewed_rectangle()
    {
        var hits = new List<MarkerHit>
        {
            new(Corner.TopLeft, 100, 100),
            new(Corner.TopRight, 500, 300),
            new(Corner.BottomLeft, 100, 400),
            new(Corner.BottomRight, 500, 400),
        };
        Assert.Null(VideoRect.FromMarkers(hits));
    }

    [Fact]
    public void Tracker_uses_small_captures_while_the_frame_is_where_it_was()
    {
        var screen = new FakeScreen(1280, 720);
        screen.PaintFrame(Video);
        long now = 0;
        var tracker = new MarkerTracker(screen, () => now);

        var first = tracker.Tick(screen.Width, screen.Height);
        Assert.Equal(ScanKind.Full, first.Scan);
        now += 33;
        var second = tracker.Tick(screen.Width, screen.Height);

        Assert.Equal(ScanKind.Local, second.Scan);
        Assert.Equal(Video, second.Rect);
        Assert.Equal(MarkerTracker.StillDelayMs, second.NextDelayMs);
        Assert.Equal(1, screen.FullCaptures);
    }

    [Fact]
    public void Tracker_follows_a_drag_with_local_captures_and_speeds_up()
    {
        var screen = new FakeScreen(1280, 720);
        screen.PaintFrame(Video);
        long now = 0;
        var tracker = new MarkerTracker(screen, () => now);
        tracker.Tick(screen.Width, screen.Height);

        var rect = Video;
        for (var step = 0; step < 10; step++)
        {
            rect = rect with { X = rect.X + 25, Y = rect.Y + 5 };
            screen.Clear();
            screen.PaintFrame(rect);
            now += 8;
            var result = tracker.Tick(screen.Width, screen.Height);
            Assert.Equal(rect, result.Rect);
            Assert.Equal(ScanKind.Local, result.Scan);
            Assert.Equal(MarkerTracker.MovingDelayMs, result.NextDelayMs);
        }
    }

    [Fact]
    public void Tracker_falls_back_to_a_full_scan_after_a_jump()
    {
        var screen = new FakeScreen(1280, 720);
        screen.PaintFrame(Video);
        long now = 0;
        var tracker = new MarkerTracker(screen, () => now);
        tracker.Tick(screen.Width, screen.Height);

        var far = new VideoRect(20, 20, 640, 360);
        screen.Clear();
        screen.PaintFrame(far);
        now += 8;
        var result = tracker.Tick(screen.Width, screen.Height);

        Assert.Equal(far, result.Rect);
        Assert.Equal(ScanKind.Full, result.Scan);
    }

    [Fact]
    public void Tracker_keeps_the_rectangle_through_a_short_loss_then_drops_it()
    {
        var screen = new FakeScreen(1280, 720);
        screen.PaintFrame(Video);
        long now = 0;
        var tracker = new MarkerTracker(screen, () => now);
        tracker.Tick(screen.Width, screen.Height);

        screen.Clear();
        now += MarkerTracker.LostGraceMs;
        Assert.Equal(Video, tracker.Tick(screen.Width, screen.Height).Rect);

        now += 1;
        var lost = tracker.Tick(screen.Width, screen.Height);
        Assert.Null(lost.Rect);
        Assert.Equal(MarkerTracker.LostDelayMs, lost.NextDelayMs);

        screen.PaintFrame(Video);
        now += 250;
        Assert.Equal(Video, tracker.Tick(screen.Width, screen.Height).Rect);
    }
}
