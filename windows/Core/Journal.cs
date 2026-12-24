using System.Globalization;
using System.Text.Json;

namespace Peek;

internal static class DailyPrompt
{
    public const int Window = 120_000;
    public static string Day(DateTimeOffset t) => t.LocalDateTime.ToString("yyyy-MM-dd", CultureInfo.InvariantCulture);
    public static int Minute(DateTime local)
    {
        // Use the same local calendar date and surprise minute as the Mac app.
        int day = (local.Date - new DateTime(1970, 1, 1)).Days;
        double seed = Math.Sin(day * 12.9898 + 78.233) * 43758.5453;
        return 540 + (int)((seed - Math.Floor(seed)) * 690);
    }
    public static bool Due(DateTimeOffset now, bool? open, bool awake, bool unlocked, bool active) =>
        open == true && awake && unlocked && active &&
        now.LocalDateTime.TimeOfDay.TotalMinutes >= Minute(now.LocalDateTime);

    public static int Remaining(long now, long ring) =>
        (int)Math.Clamp(Math.Ceiling((ring + Window - now) / 1000.0), 0, 120);
}

internal sealed record Entry(string Id, string Day, long Taken, long Late, string Caption, bool Favorite);
internal sealed record PromptState(string Day, long Ring, bool Saved);
internal sealed class RequestError(int status, string message) : Exception(message)
{
    public int Status { get; } = status;
}

internal sealed class Journal
{
    private readonly object gate = new();
    private readonly string promptPath;
    private readonly Dictionary<string, string> photos = new();
    private readonly Dictionary<string, string> tickets = new();
    private static readonly JsonSerializerOptions json = new(JsonSerializerDefaults.Web);
    private long last;
    public string Folder { get; }

    public Journal(string root)
    {
        Folder = Path.Combine(root, "Memories");
        Directory.CreateDirectory(Folder);
        promptPath = Path.Combine(root, "prompt.json");
        if (File.Exists(promptPath)) last = JsonSerializer.Deserialize<long>(File.ReadAllBytes(promptPath));
    }

    private static void Write<T>(string path, T value)
    {
        var temp = path + "." + Guid.NewGuid().ToString("N") + ".tmp";
        try
        {
            File.WriteAllBytes(temp, JsonSerializer.SerializeToUtf8Bytes(value, json));
            File.Move(temp, path, overwrite: true);
        }
        finally { File.Delete(temp); }
    }

    public PromptState State(DateTimeOffset now, bool start = false)
    {
        lock (gate)
        {
            string day = DailyPrompt.Day(now);
            bool saved = File.Exists(Path.Combine(Folder, day, "entry.json"));
            long ring = last > 0 && DailyPrompt.Day(DateTimeOffset.FromUnixTimeMilliseconds(last)) == day ? last : 0;
            if (start && !saved && ring == 0)
            {
                ring = now.ToUnixTimeMilliseconds();
                Write(promptPath, ring);
                last = ring;
            }
            return new(day, ring, saved);
        }
    }

    // Atomically claim the prompt, including when a tab starts a capture at the same time.
    public bool TryRing(DateTimeOffset now)
    {
        lock (gate)
        {
            var state = State(now);
            if (state.Saved || state.Ring != 0) return false;
            State(now, true);
            return true;
        }
    }

    private static bool IsLink(string path) => File.GetAttributes(path).HasFlag(FileAttributes.ReparsePoint);
    private IEnumerable<Entry> Entries()
    {
        foreach (var dir in Directory.EnumerateDirectories(Folder).OrderDescending(StringComparer.Ordinal))
        {
            string day = Path.GetFileName(dir);
            if (!DateOnly.TryParseExact(day, "yyyy-MM-dd", CultureInfo.InvariantCulture, DateTimeStyles.None, out _) || IsLink(dir)) continue;
            var file = Path.Combine(dir, "entry.json");
            if (!File.Exists(file) || IsLink(file)) continue;
            Entry? entry;
            try { entry = JsonSerializer.Deserialize<Entry>(File.ReadAllBytes(file), json); }
            catch (JsonException) { continue; }
            if (entry?.Day == day && !string.IsNullOrWhiteSpace(entry.Id)) yield return entry;
        }
    }

    private string Ticket(string day, string filename)
    {
        string path = Path.Combine(Folder, day, filename);
        if (!tickets.TryGetValue(path, out var url))
        {
            url = "/photo/" + Guid.NewGuid().ToString("N");
            tickets[path] = url;
            photos[url] = path;
        }
        return url;
    }

    public byte[]? Photo(string url)
    {
        lock (gate)
        {
            if (!photos.TryGetValue(url, out var path) || !File.Exists(path) ||
                IsLink(Path.GetDirectoryName(path)!) || IsLink(path)) return null;
            return File.ReadAllBytes(path);
        }
    }

    private object Present(Entry item) => new {
        item.Id, item.Day, item.Taken, item.Late, item.Caption, item.Favorite,
        screen = Ticket(item.Day, "screen.jpg"), face = Ticket(item.Day, "face.jpg")
    };

    public object List()
    {
        lock (gate) return new { posts = Entries().Select(Present).ToArray() };
    }

    private static string Field(JsonElement body, string key) =>
        body.TryGetProperty(key, out var field) && field.ValueKind == JsonValueKind.String ? field.GetString()! : "";

    private static byte[] Jpeg(JsonElement body, string key)
    {
        if (body.TryGetProperty(key, out var photo) && photo.ValueKind == JsonValueKind.String &&
            photo.TryGetBytesFromBase64(out var bytes) && bytes.Length is > 100 and <= 4194304 &&
            bytes[0] == 255 && bytes[1] == 216 && bytes[2] == 255 && bytes[^2] == 255 && bytes[^1] == 217) return bytes;
        throw new RequestError(400, "A screenshot and webcam photo are required. Each must be a JPEG up to 4 MB.");
    }

    public (int Status, object Body) Save(JsonElement body, DateTimeOffset now)
    {
        if (body.ValueKind != JsonValueKind.Object) throw new RequestError(400, "Expected an object.");
        var action = Field(body, "action");
        string caption = Field(body, "caption").Trim();
        if (caption.Length > 180) throw new RequestError(400, "Keep the caption under 181 characters.");
        lock (gate)
        {
            if (action == "create")
            {
                if (!long.TryParse(Field(body, "taken"), out long ms) ||
                    Math.Abs((double)now.ToUnixTimeMilliseconds() - ms) >= TimeSpan.FromHours(48).TotalMilliseconds)
                    throw new RequestError(400, "Check your PC’s clock and try again.");
                var taken = DateTimeOffset.FromUnixTimeMilliseconds(ms);
                string day = DailyPrompt.Day(taken);
                if (day != Field(body, "day")) throw new RequestError(400, "Capture date doesn't match.");
                string dest = Path.Combine(Folder, day);
                if (Directory.Exists(dest)) throw new RequestError(409, "There’s already a Peek for this day.");
                var face = Jpeg(body, "face");
                var screen = Jpeg(body, "screen");
                long ring = State(taken).Ring;
                var entry = new Entry(Guid.NewGuid().ToString(), day, ms,
                    ring > 0 ? Math.Max(0, ms - ring - DailyPrompt.Window) : 0, caption, false);
                var temp = Path.Combine(Folder, ".saving-" + entry.Id);
                Directory.CreateDirectory(temp);
                try
                {
                    File.WriteAllBytes(Path.Combine(temp, "screen.jpg"), screen);
                    File.WriteAllBytes(Path.Combine(temp, "face.jpg"), face);
                    Write(Path.Combine(temp, "entry.json"), entry);
                    Directory.Move(temp, dest);
                }
                finally { if (Directory.Exists(temp)) Directory.Delete(temp, true); }
                return (201, Present(entry));
            }

            var id = Field(body, "id");
            Entry current = Entries().FirstOrDefault(x => x.Id == id) ?? throw new RequestError(404, "Peek not found.");
            string dir = Path.Combine(Folder, current.Day);
            if (action == "delete")
            {
                foreach (var file in new[] { "screen.jpg", "face.jpg", "entry.json" })
                {
                    var path = Path.Combine(dir, file);
                    File.Delete(path);
                    if (tickets.Remove(path, out var url)) photos.Remove(url);
                }
                if (!Directory.EnumerateFileSystemEntries(dir).Any()) Directory.Delete(dir);
                return (200, new { ok = true });
            }
            var updated = action switch
            {
                "favorite" when body.TryGetProperty("favorite", out var flag) && flag.ValueKind is JsonValueKind.True or JsonValueKind.False =>
                    current with { Favorite = flag.GetBoolean() },
                "caption" => current with { Caption = caption },
                _ => throw new RequestError(400, "Unknown action.")
            };
            Write(Path.Combine(dir, "entry.json"), updated);
            return (200, Present(updated));
        }
    }
}
