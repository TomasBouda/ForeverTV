namespace ForeverTV.Core;

public enum CompatibilityProblem { None, AddonTooOld, AppTooOld }

/// <summary>
/// Whether the addon and this app understand each other (ADR 0016). The addon sends its protocol number in a colour
/// cell; a change to what the addon draws or the app reads raises <see cref="AppProtocol"/>.
/// </summary>
public static class Compatibility
{
    /// <summary>Addons from before the protocol cell (0.1.0, 0.2.0): markers, play state and volume cells.</summary>
    public const int LegacyProtocol = 1;

    /// <summary>The protocol this app reads: 2 added the protocol and subtitles cells, 3 the skip cell (ADR 0018).</summary>
    public const int AppProtocol = 3;

    /// <summary>The oldest addon protocol this app still works with.</summary>
    public const int MinAddonProtocol = 1;

    /// <summary>Checks an addon's protocol number; null means an addon without the cell.</summary>
    public static CompatibilityProblem Check(int? addonProtocol)
    {
        var protocol = addonProtocol ?? LegacyProtocol;
        if (protocol < MinAddonProtocol) return CompatibilityProblem.AddonTooOld;
        if (protocol > AppProtocol) return CompatibilityProblem.AppTooOld;
        return CompatibilityProblem.None;
    }

    /// <summary>What the player is told, in the TV and in a notification; null when all is well.</summary>
    public static string? Message(CompatibilityProblem problem) => problem switch
    {
        CompatibilityProblem.AddonTooOld => "The Gazzik's TV addon is too old for this app. Update the addon, then /reload.",
        CompatibilityProblem.AppTooOld => "This Gazzik's TV app is too old for the addon. Tray menu: Check for updates.",
        _ => null,
    };
}
