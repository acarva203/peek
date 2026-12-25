using System.Security.Cryptography;

namespace Peek;

internal sealed class Sessions
{
    private readonly object gate = new();
    private readonly Dictionary<string, DateTimeOffset> grants = new(), tabs = new();
    private readonly Func<DateTimeOffset> now;
    public Sessions(Func<DateTimeOffset>? clock = null) => now = clock ?? (() => DateTimeOffset.UtcNow);
    private static string Token() => Convert.ToHexString(RandomNumberGenerator.GetBytes(32));
    public string Launch()
    {
        lock (gate)
        {
            var time = now();
            foreach (var map in new[] { grants, tabs })
                foreach (var expired in map.Where(pair => pair.Value <= time).Select(pair => pair.Key).ToArray())
                    map.Remove(expired);
            var token = Token();
            grants[token] = time.AddMinutes(1);
            return token;
        }
    }
    public string? Exchange(string grant)
    {
        lock (gate)
        {
            var time = now();
            if (!grants.Remove(grant, out var end) || end <= time) return null;
            var key = Token();
            tabs[key] = time.AddMinutes(10);
            return key;
        }
    }
    public bool Valid(string key, bool active = false)
    {
        lock (gate)
        {
            var time = now();
            if (!tabs.TryGetValue(key, out var expiry) || expiry <= time) { tabs.Remove(key); return false; }
            if (active) tabs[key] = time.AddMinutes(10);
            return true;
        }
    }
    public void Close(string key)
    {
        lock (gate) tabs.Remove(key);
    }
    public void Revoke()
    {
        lock (gate) { grants.Clear(); tabs.Clear(); }
    }
}
