namespace Plugview.Windows.Ui;

/// <summary>The console checklists (<c>spec/README.md</c>, "Signal watch and picture help"), in English; the window shows them through <see cref="Strings.Text"/>.</summary>
internal static class SignalHelp
{
    public static readonly string[] Picture =
    [
        "PlayStation 5: Settings › System › HDMI › turn off Enable HDCP. PlayStation 4: Settings › System › turn off Enable HDCP.",
        "Set the console to 1080p, and turn off 120 Hz and VRR output.",
        "Nintendo Switch: it must sit in its dock. Switch Lite has no video output.",
        "Unplug the HDMI cable from the card and plug it back in.",
    ];

    public static readonly string[] Sound =
    [
        "PlayStation 5: Settings › Sound › Audio Output › Audio Format (Priority) › Linear PCM.",
        "Xbox: Settings › General › Volume & audio output › HDMI audio › Stereo uncompressed.",
        "Nintendo Switch 2: set TV sound to Stereo.",
        "Unplug headphones from the controller or the console: game sound then goes back to HDMI.",
    ];
}
