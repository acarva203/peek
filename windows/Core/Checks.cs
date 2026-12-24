using System.Net.Http.Json;
using System.Text.Json;

namespace Peek;

// Run against an isolated temporary archive and the real, bundled public examples.
internal static class Checks
{
    private static void Check(bool ok, string label)
    {
        if (!ok) throw new InvalidOperationException("Check failed: " + label);
    }

    public static async Task Run(string www)
    {
        var local = DateTime.Today.AddHours(21);
        for (int i = 0; i < 730; ++i)
            Check(DailyPrompt.Minute(local.AddDays(i)) is >= 540 and < 1230, "surprise minute");
        Check(!DailyPrompt.Due(local.Date, true, true, true, true), "early");
        Check(!DailyPrompt.Due(local, null, true, true, true), "unknown lid");
        Check(!DailyPrompt.Due(local, false, true, true, true), "closed lid");
        Check(!DailyPrompt.Due(local, true, false, true, true), "sleep");
        Check(!DailyPrompt.Due(local, true, true, false, true), "lock");
        Check(!DailyPrompt.Due(local, true, true, true, false), "idle");
        Check(DailyPrompt.Due(local, true, true, true, true), "available");
        Check(DailyPrompt.Remaining(0, 0) == 120 && DailyPrompt.Remaining(119999, 0) == 1 &&
            DailyPrompt.Remaining(120000, 0) == 0, "timer boundary");

        var root = Directory.CreateTempSubdirectory("peek-tests-").FullName;
        try
        {
            var journal = new Journal(root);
            var then = new DateTimeOffset(local);
            Check(journal.TryRing(then) && !new Journal(root).TryRing(then.AddMinutes(3)), "one prompt across restarts");
            Check(journal.TryRing(then.AddDays(1)), "new day");
            var sample = new Journal(Path.Combine(root, "api"));
            var jpeg = await File.ReadAllBytesAsync(Path.Combine(www, "examples", "window.jpg"));
            var face = await File.ReadAllBytesAsync(Path.Combine(www, "examples", "outdoors.jpg"));
            await using var host = new LocalSite(sample, www);
            await host.StartAsync(0);
            var launch = new Uri(host.LaunchUrl);
            Check(launch.IsLoopback && launch.Host == "127.0.0.1", "loopback");
            using var client = new HttpClient(new HttpClientHandler { UseProxy = false }) {
                BaseAddress = new Uri(launch.GetLeftPart(UriPartial.Authority)), Timeout = TimeSpan.FromSeconds(10)
            };
            const string path = "/api/peeks";
            Check((await client.GetStringAsync("/")).Contains("peek.js"), "html");
            Check((await client.GetStringAsync("/peek.js")).Contains("system tray"), "Windows UI");
            Check((int)(await client.GetAsync(path)).StatusCode == 401, "private archive");
            client.DefaultRequestHeaders.Add("X-Peek", launch.Fragment["#open=".Length..]);
            client.DefaultRequestHeaders.Add("Origin", "https://example.com");
            Check((int)(await client.GetAsync(path)).StatusCode == 403, "foreign page");
            client.DefaultRequestHeaders.Remove("Origin");
            var prompt = await client.PostAsJsonAsync("/api/prompt", new { action = "start" });
            var state = await prompt.Content.ReadFromJsonAsync<PromptState>();
            Check(state is { Saved: false, Ring: > 0 }, "manual prompt");
            var taken = DateTimeOffset.FromUnixTimeMilliseconds(state!.Ring);
            long late = taken.LocalDateTime.Hour < 23 ? 1000 : 0;
            if (late > 0) taken = taken.AddMilliseconds(121000);
            var body = new {
                action = "create", taken = taken.ToUnixTimeMilliseconds().ToString(),
                day = DailyPrompt.Day(taken), caption = "First pair", screen = jpeg, face
            };
            Check((int)(await client.PostAsJsonAsync(path, new { action = "create", body.day, body.taken, body.screen })).StatusCode == 400, "webcam required");
            var created = await client.PostAsJsonAsync(path, body);
            Check((int)created.StatusCode == 201, "save");
            var pair = await created.Content.ReadFromJsonAsync<JsonElement>();
            var id = pair.GetProperty("id").GetString();
            var photo = pair.GetProperty("face").GetString()!;
            Check(pair.GetProperty("late").GetInt64() == late, "lateness");
            Check((await client.GetByteArrayAsync(photo)).SequenceEqual(face), "exact JPEG");
            var screen = await client.GetAsync(pair.GetProperty("screen").GetString());
            Check(screen.Headers.CacheControl?.NoStore == true && (await screen.Content.ReadAsByteArrayAsync()).SequenceEqual(jpeg), "uncached screen");
            Check((int)(await client.PostAsJsonAsync(path, body)).StatusCode == 409, "one save daily");
            Check((await client.PostAsJsonAsync(path, new { id, action = "caption", caption = "New caption" })).IsSuccessStatusCode, "caption");
            Check((await client.PostAsJsonAsync(path, new { id, action = "favorite", favorite = true })).IsSuccessStatusCode, "favorite");
            var reload = new Journal(Path.Combine(root, "api"));
            var saved = JsonSerializer.SerializeToElement(reload.List(), new JsonSerializerOptions(JsonSerializerDefaults.Web)).GetProperty("posts")[0];
            Check(saved.GetProperty("favorite").GetBoolean() && saved.GetProperty("caption").GetString() == "New caption", "reload");
            Check(reload.Photo(photo) == null, "old URLs expire");
            Check((int)(await client.PostAsJsonAsync(path, new { id, action = "share" })).StatusCode == 400, "no sharing");
            Check((await client.PostAsJsonAsync(path, new { id, action = "delete" })).IsSuccessStatusCode, "delete");
            Check((int)(await client.GetAsync(photo)).StatusCode == 404 && !Directory.EnumerateFileSystemEntries(sample.Folder).Any(), "cleanup");
        }
        finally { Directory.Delete(root, true); }
        Console.WriteLine("Passed schedule, session, local API, screen + webcam, persistence and deletion checks.");
    }
}
