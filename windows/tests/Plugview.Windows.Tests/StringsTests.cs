using System.Runtime.InteropServices;
using System.Text.RegularExpressions;
using Plugview.Windows.Playback;
using Plugview.Windows.Ui;

namespace Plugview.Windows.Tests;

public sealed partial class StringsTests
{
    [Fact]
    public void SpanishCoversEveryEnglishKey()
    {
        var keys = EnglishKeys();
        Assert.True(keys.Count >= 60, $"found only {keys.Count} keys; did the call syntax change?");
        Assert.Equal([], [.. keys.Where(key => !Strings.Spanish.ContainsKey(key)).Order(StringComparer.Ordinal)]);
        Assert.Equal([], [.. Strings.Spanish.Keys.Where(key => !keys.Contains(key)).Order(StringComparer.Ordinal)]);
    }

    [Fact]
    public void SpanishKeepsPlaceholdersAndNames()
    {
        string[] names = ["plugview", "PlayStation", "Xbox", "Nintendo Switch", "HDCP", "HDMI", "VRR", "Dolby", "OBS", "Discord", "PC"];
        foreach (var (english, spanish) in Strings.Spanish)
        {
            Assert.Equal(Placeholders(english), Placeholders(spanish));
            Assert.Equal(english.Count(character => character == '\n'), spanish.Count(character => character == '\n'));
            foreach (var name in names) Assert.True(Count(english, name) == Count(spanish, name), $"{name} in {english}");
            Assert.DoesNotContain("PlugView", spanish, StringComparison.Ordinal);
        }
    }

    [Fact]
    public void EnglishIsTheFallbackOffWindows()
    {
        Assert.Equal("Play", Strings.Text("Play"));
        Assert.Equal("Play Cam Link 4K", Strings.Format("Play {0}", "Cam Link 4K"));
    }

    [Theory]
    [InlineData(0xC00D3704u, "Cam Link 4K is open in another app (OBS, Discord, Camera). Close it and start plugview again.")]
    [InlineData(0xC00D3EA2u, "Cam Link 4K was disconnected.")]
    [InlineData(0x80070005u, "Windows blocks camera access. Turn on Settings › Privacy & security › Camera › Let desktop apps access your camera.")]
    public void CaptureErrorsStayEnglishForTheCommand(uint result, string expected)
    {
        var error = Marshal.GetExceptionForHR(unchecked((int)result)) ?? throw new InvalidOperationException("no exception for a failure HRESULT");
        Assert.Equal(expected, CaptureErrors.Describe(error, "Cam Link 4K"));
        Assert.Equal(expected, CaptureErrors.DescribeForWindow(error, "Cam Link 4K"));
    }

    private static int Count(string text, string name) => Regex.Count(text, Regex.Escape(name));

    private static string[] Placeholders(string text) => [.. Placeholder().Matches(text).Select(match => match.Value).Order(StringComparer.Ordinal)];

    /// <summary>Every literal the window passes to <c>Strings.Text</c> or <c>Strings.Format</c> (both arms of a ternary), read from the sources, plus the checklists, which go through <c>Strings.Text</c> line by line.</summary>
    private static HashSet<string> EnglishKeys()
    {
        var keys = new HashSet<string>(SignalHelp.Picture.Concat(SignalHelp.Sound), StringComparer.Ordinal);
        foreach (var file in Directory.EnumerateFiles(Path.Combine(WindowsRoot(), "src", "Plugview.Windows"), "*.cs", SearchOption.AllDirectories))
        {
            if (Path.GetFileName(file) == "Strings.cs") continue;
            var source = File.ReadAllText(file);
            foreach (Match call in Call().Matches(source))
            {
                var argument = FirstArgument(source, call.Index + call.Length);
                foreach (Match literal in Literal().Matches(argument)) keys.Add(Regex.Unescape(literal.Groups[1].Value));
            }
        }
        return keys;
    }

    /// <summary>The text of the first argument, from just after the opening parenthesis to the first top-level comma or the closing parenthesis.</summary>
    private static string FirstArgument(string source, int start)
    {
        var depth = 0;
        var isInString = false;
        for (var index = start; index < source.Length; index++)
        {
            var character = source[index];
            if (isInString)
            {
                if (character == '\\') index++;
                else if (character == '"') isInString = false;
            }
            else if (character == '"') isInString = true;
            else if (character is '(' or '[') depth++;
            else if (character is ')' or ']' && depth-- == 0) return source[start..index];
            else if (character == ',' && depth == 0) return source[start..index];
        }
        return source[start..];
    }

    private static string WindowsRoot([System.Runtime.CompilerServices.CallerFilePath] string thisFile = "") =>
        Path.GetFullPath(Path.Combine(Path.GetDirectoryName(thisFile)!, "..", ".."));

    /// <summary><c>format(</c> is <see cref="CaptureErrors"/>' formatter, <see cref="Strings.Format"/> for the window.</summary>
    [GeneratedRegex(@"\b(?:Strings\.(?:Text|Format)|format)\(")]
    private static partial Regex Call();

    [GeneratedRegex(@"(?<![$@\w])""((?:[^""\\]|\\.)*)""")]
    private static partial Regex Literal();

    [GeneratedRegex(@"\{\d+\}")]
    private static partial Regex Placeholder();
}
