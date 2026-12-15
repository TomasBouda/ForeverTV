namespace ForeverTV.Core;

/// <summary>
/// Turns the addon's running skip total (ADR 0018) into seconds to skip. The first total after the TV appears only sets
/// the base: the addon starts at 0 after every login or /reload, which is not a skip.
/// </summary>
public sealed class SkipCounter
{
    private int? _last;

    /// <summary>Seconds to skip in this tick, negative for back, 0 for none.</summary>
    public int Update(bool visible, int? total)
    {
        if (!visible)
        {
            _last = null;
            return 0;
        }
        if (total is not { } now) return 0;
        var steps = _last is { } last ? now - last : 0;
        _last = now;
        // The shorter way round the modulus.
        if (steps > MarkerDetector.SkipTotals / 2) steps -= MarkerDetector.SkipTotals;
        else if (steps < -MarkerDetector.SkipTotals / 2) steps += MarkerDetector.SkipTotals;
        return steps * MarkerDetector.SkipStepSeconds;
    }
}
