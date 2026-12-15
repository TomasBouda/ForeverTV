namespace ForeverTV.Core;

public enum Corner { TopLeft, TopRight, BottomLeft, BottomRight }

/// <summary>A marker's top-left pixel, in the game window's client coordinates.</summary>
public readonly record struct MarkerHit(Corner Corner, int X, int Y);

/// <summary>Part of the game window's client area as 32 bpp BGRA, top-down.</summary>
public sealed record PixelRegion(byte[] Pixels, int Width, int Height, int OriginX, int OriginY);

/// <summary>
/// Finds the four corner markers the addon draws. A marker is three 6 x 6 px cells side by side in saturated colours;
/// the order of the colours says which corner it is. Cells are sampled at their centres, so blended edges from a
/// fractional frame position do not matter.
/// </summary>
public static class MarkerDetector
{
    public const int CellSize = 6;
    public const int MarkerWidth = CellSize * 3;
    public const int MarkerHeight = CellSize;

    private enum Hue { None, Magenta, Green, Cyan }

    private readonly record struct Pattern(Corner Corner, Hue A, Hue B, Hue C);

    private static readonly Pattern[] Patterns =
    [
        new(Corner.TopLeft, Hue.Magenta, Hue.Green, Hue.Cyan),
        new(Corner.TopRight, Hue.Green, Hue.Cyan, Hue.Magenta),
        new(Corner.BottomLeft, Hue.Cyan, Hue.Magenta, Hue.Green),
        new(Corner.BottomRight, Hue.Magenta, Hue.Cyan, Hue.Green),
    ];

    /// <summary>Scans a region and returns the first hit for each wanted corner (all four when null).</summary>
    public static List<MarkerHit> Find(PixelRegion region, Corner? only = null)
    {
        var hits = new List<MarkerHit>(4);
        var wanted = only is null ? 4 : 1;
        for (var y = 0; y < region.Height && hits.Count < wanted; y += 2)
        {
            for (var x = 0; x < region.Width - 2 * CellSize; x += 2)
            {
                var first = HueAt(region, x, y);
                if (first == Hue.None) continue;
                foreach (var pattern in Patterns)
                {
                    if (pattern.A != first || (only is not null && pattern.Corner != only)) continue;
                    if (hits.Exists(h => h.Corner == pattern.Corner)) continue;
                    if (!Matches(region, x, y, pattern)) continue;
                    var hit = Refine(region, x, y, pattern);
                    if (IsSolid(region, hit, pattern)) hits.Add(hit);
                }
            }
        }
        return hits;
    }

    /// <summary>
    /// The cell right of the top-left marker carries the play state: green plays, cyan pauses. Neither colour after the
    /// marker's own green and cyan forms another corner's pattern. Null when the cell is not readable in this region.
    /// </summary>
    public static bool? ReadPlaying(PixelRegion region, MarkerHit topLeft)
    {
        var x = topLeft.X - region.OriginX + MarkerWidth + CellSize / 2;
        var y = topLeft.Y - region.OriginY + CellSize / 2;
        return HueAt(region, x, y) switch
        {
            Hue.Green => true,
            Hue.Cyan => false,
            _ => null,
        };
    }

    /// <summary>Volume steps the addon can ask for; 0 is silent, <see cref="VolumeSteps"/> is full volume.</summary>
    public const int VolumeSteps = 10;

    /// <summary>Red of the volume cell for a step: 55 + 20 per step, green and blue zero.</summary>
    public static int VolumeRed(int step) => 55 + 20 * step;

    /// <summary>
    /// The second cell right of the top-left marker carries the volume step (ADR 0013): pure red, brighter for louder.
    /// Green and blue stay low, so it is never one of the marker hues. Null when the cell is not there (an older addon,
    /// the cell not in this region) or not a volume red.
    /// </summary>
    public static int? ReadVolume(PixelRegion region, MarkerHit topLeft)
    {
        var x = topLeft.X - region.OriginX + MarkerWidth + CellSize + CellSize / 2;
        var y = topLeft.Y - region.OriginY + CellSize / 2;
        if (x < 0 || y < 0 || x >= region.Width || y >= region.Height) return null;
        var i = (y * region.Width + x) * 4;
        int blue = region.Pixels[i], green = region.Pixels[i + 1], red = region.Pixels[i + 2];
        if (green > 30 || blue > 30 || red < VolumeRed(0) - 10) return null;
        var step = (int)Math.Round((red - VolumeRed(0)) / 20.0, MidpointRounding.AwayFromZero);
        return Math.Clamp(step, 0, VolumeSteps);
    }

    /// <summary>The highest protocol number the protocol cell can carry.</summary>
    public const int MaxProtocol = 10;

    /// <summary>Blue of the protocol cell for a protocol number: 55 + 20 per number, red and green zero.</summary>
    public static int ProtocolBlue(int protocol) => 55 + 20 * protocol;

    /// <summary>
    /// The third cell right of the top-left marker carries the addon's protocol number (ADR 0016): pure blue, brighter
    /// for higher. Red and green stay low, so it is never one of the marker hues. Null when the cell is not there (an
    /// addon from before the cell, or the cell not in this region).
    /// </summary>
    public static int? ReadProtocol(PixelRegion region, MarkerHit topLeft)
    {
        var x = topLeft.X - region.OriginX + MarkerWidth + 2 * CellSize + CellSize / 2;
        var y = topLeft.Y - region.OriginY + CellSize / 2;
        if (x < 0 || y < 0 || x >= region.Width || y >= region.Height) return null;
        var i = (y * region.Width + x) * 4;
        int blue = region.Pixels[i], green = region.Pixels[i + 1], red = region.Pixels[i + 2];
        if (green > 30 || red > 30 || blue < ProtocolBlue(0) - 10) return null;
        var protocol = (int)Math.Round((blue - ProtocolBlue(0)) / 20.0, MidpointRounding.AwayFromZero);
        return Math.Clamp(protocol, 0, MaxProtocol);
    }

    /// <summary>
    /// The fourth cell right of the top-left marker carries the addon's subtitles (CC) switch (ADR 0017): yellow
    /// (255, 255, 0) on, olive (128, 128, 0) off. Null when the cell is not there (the player never used the switch, an
    /// older addon) or not one of the two.
    /// </summary>
    public static bool? ReadSubtitles(PixelRegion region, MarkerHit topLeft)
    {
        var x = topLeft.X - region.OriginX + MarkerWidth + 3 * CellSize + CellSize / 2;
        var y = topLeft.Y - region.OriginY + CellSize / 2;
        if (x < 0 || y < 0 || x >= region.Width || y >= region.Height) return null;
        var i = (y * region.Width + x) * 4;
        int blue = region.Pixels[i], green = region.Pixels[i + 1], red = region.Pixels[i + 2];
        if (blue > 50 || Math.Abs(red - green) > 30) return null;
        if (red > 200) return true;
        if (red is > 95 and < 165) return false;
        return null;
    }

    /// <summary>Seconds in one step of the skip cell, and the totals it can carry before it starts again at 0.</summary>
    public const int SkipStepSeconds = 10, SkipTotals = 64;

    /// <summary>Red or green of the skip cell for an octal digit.</summary>
    public static int SkipLevel(int digit) => 80 + 25 * digit;

    /// <summary>
    /// The fifth cell right of the top-left marker carries the addon's running total of 10-second skips, modulo 64
    /// (ADR 0018): the high octal digit in red, the low one in green, no blue. Red never drops to the marker green's
    /// level, so it is never a marker hue. Null when the cell is not there or a channel lies between two digits.
    /// </summary>
    public static int? ReadSkip(PixelRegion region, MarkerHit topLeft)
    {
        var x = topLeft.X - region.OriginX + MarkerWidth + 4 * CellSize + CellSize / 2;
        var y = topLeft.Y - region.OriginY + CellSize / 2;
        if (x < 0 || y < 0 || x >= region.Width || y >= region.Height) return null;
        var i = (y * region.Width + x) * 4;
        if (region.Pixels[i] > 30) return null;
        return Digit(region.Pixels[i + 2]) is { } high && Digit(region.Pixels[i + 1]) is { } low ? high * 8 + low : null;

        static int? Digit(int level)
        {
            var digit = (int)Math.Round((level - SkipLevel(0)) / 25.0, MidpointRounding.AwayFromZero);
            return digit is >= 0 and < 8 && Math.Abs(level - SkipLevel(digit)) <= 8 ? digit : null;
        }
    }

    private static bool Matches(PixelRegion r, int x, int y, Pattern p) =>
        HueAt(r, x, y) == p.A && HueAt(r, x + CellSize, y) == p.B && HueAt(r, x + 2 * CellSize, y) == p.C;

    /// <summary>Every sample point inside the first cell matches, so the middle of that run is the cell's centre.</summary>
    private static MarkerHit Refine(PixelRegion r, int x, int y, Pattern p)
    {
        int left = x, right = x;
        while (Matches(r, left - 1, y, p)) left--;
        while (Matches(r, right + 1, y, p)) right++;
        var middleX = (left + right) / 2;
        int top = y, bottom = y;
        while (Matches(r, middleX, top - 1, p)) top--;
        while (Matches(r, middleX, bottom + 1, p)) bottom++;
        var half = (CellSize - 1) / 2.0;
        return new MarkerHit(p.Corner,
            r.OriginX + (int)Math.Round((left + right) / 2.0 - half, MidpointRounding.AwayFromZero),
            r.OriginY + (int)Math.Round((top + bottom) / 2.0 - half, MidpointRounding.AwayFromZero));
    }

    /// <summary>Three sample points can match by chance on a busy picture, so the inside of every cell must match.</summary>
    private static bool IsSolid(PixelRegion r, MarkerHit hit, Pattern p)
    {
        var left = hit.X - r.OriginX;
        var top = hit.Y - r.OriginY;
        Hue[] hues = [p.A, p.B, p.C];
        for (var cell = 0; cell < hues.Length; cell++)
        {
            for (var y = 1; y < CellSize - 1; y++)
            {
                for (var x = 1; x < CellSize - 1; x++)
                {
                    if (HueAt(r, left + cell * CellSize + x, top + y) != hues[cell]) return false;
                }
            }
        }
        return true;
    }

    private static Hue HueAt(PixelRegion r, int x, int y)
    {
        if (x < 0 || y < 0 || x >= r.Width || y >= r.Height) return Hue.None;
        var i = (y * r.Width + x) * 4;
        int blue = r.Pixels[i], green = r.Pixels[i + 1], red = r.Pixels[i + 2];
        const int high = 200, low = 70;
        if (green < low && red > high && blue > high) return Hue.Magenta;
        if (green > high && red < low && blue < low) return Hue.Green;
        if (green > high && red < low && blue > high) return Hue.Cyan;
        return Hue.None;
    }
}
