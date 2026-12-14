using System.Text.Json;

namespace FloatBrowser;

public class Bookmark
{
    public string Title { get; set; } = "";
    public string Url { get; set; } = "";
}

// Everything the app remembers between launches, stored in %APPDATA%\FloatBrowser\settings.json.
// Website logins (cookies) are kept separately by WebView2 in %LOCALAPPDATA%\FloatBrowser\WebView2.
public class Settings
{
    public int? X { get; set; }
    public int? Y { get; set; }
    public int Width { get; set; } = 480;
    public int Height { get; set; } = 300;
    public double Opacity { get; set; } = 1.0;
    public bool ToolbarHidden { get; set; }
    public List<string> Tabs { get; set; } = new();
    public int CurrentTab { get; set; }
    public List<Bookmark> Bookmarks { get; set; } = new();

    static readonly string Dir = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.ApplicationData), "FloatBrowser");
    static readonly string FilePath = Path.Combine(Dir, "settings.json");
    static readonly JsonSerializerOptions Options = new() { WriteIndented = true };

    public static Settings Load()
    {
        try
        {
            if (File.Exists(FilePath))
                return JsonSerializer.Deserialize<Settings>(File.ReadAllText(FilePath)) ?? new Settings();
        }
        catch { /* unreadable file: start fresh */ }
        return new Settings();
    }

    public void Save()
    {
        try
        {
            Directory.CreateDirectory(Dir);
            var tmp = FilePath + ".tmp";
            File.WriteAllText(tmp, JsonSerializer.Serialize(this, Options));
            File.Move(tmp, FilePath, overwrite: true);
        }
        catch { /* best effort */ }
    }
}
