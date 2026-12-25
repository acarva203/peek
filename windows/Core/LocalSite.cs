using System.Net;
using System.Security.Cryptography;
using System.Text.Json;
using Microsoft.AspNetCore.Builder;
using Microsoft.AspNetCore.Hosting;
using Microsoft.AspNetCore.Http;
using Microsoft.Extensions.Logging;

namespace Peek;

internal sealed class LocalSite(Journal archive, string www) : IAsyncDisposable
{
    private readonly Sessions sessions = new();
    public void Revoke() { sessions.Revoke(); archive.ClearTickets(); }
    private WebApplication? server;
    private string origin = "";
    public string LaunchUrl => origin + "/#open=" + sessions.Launch();

    // Map only bundled public resources. Never resolve a URL against the archive.
    private readonly Dictionary<string, (string Path, string Type)> files =
        Directory.EnumerateFiles(www, "*", SearchOption.AllDirectories)
            .ToDictionary(file => "/" + Path.GetRelativePath(www, file).Replace('\\', '/'),
                file => (file, Path.GetExtension(file) switch {
                    ".html" => "text/html; charset=utf-8",
                    ".css" => "text/css",
                    ".js" => "text/javascript",
                    ".svg" => "image/svg+xml",
                    ".jpg" => "image/jpeg",
                    ".webp" => "image/webp",
                    ".woff2" => "font/woff2",
                    _ => "text/plain; charset=utf-8"
                }), StringComparer.Ordinal);

    public async Task StartAsync(int port = 47631)
    {
        var builder = WebApplication.CreateSlimBuilder(new WebApplicationOptions {
            ContentRootPath = AppContext.BaseDirectory, Args = []
        });
        builder.Configuration.Sources.Clear();
        builder.Logging.ClearProviders();
        builder.WebHost.ConfigureKestrel(k => {
            k.AddServerHeader = false;
            k.Limits.MaxRequestBodySize = 12 * 1024 * 1024;
            k.Listen(IPAddress.Loopback, port);
        });
        var app = builder.Build();
        app.Run(Handle);
        try { await app.StartAsync().ConfigureAwait(false); }
        catch (IOException) when (port != 0)
        {
            await app.DisposeAsync().ConfigureAwait(false);
            await StartAsync(0).ConfigureAwait(false);
            return;
        }
        server = app;
        origin = app.Urls.Single();
    }

    private async Task Handle(HttpContext context)
    {
        var request = context.Request;
        var response = context.Response;
        var headers = response.Headers;
        headers.CacheControl = "no-store, private";
        headers["Referrer-Policy"] = "no-referrer";
        headers["X-Frame-Options"] = "DENY";
        headers["X-Content-Type-Options"] = "nosniff";
        headers["Cross-Origin-Resource-Policy"] = "same-origin";
        headers["Permissions-Policy"] = "camera=(self), display-capture=(self), microphone=(), geolocation=()";
        headers["Content-Security-Policy"] = "default-src 'self'; img-src 'self' blob:; media-src 'self' blob:; connect-src 'self'; frame-ancestors 'none'; base-uri 'none'; object-src 'none'; form-action 'none'";

        async Task Reply(int status, object data)
        {
            response.StatusCode = status;
            await response.WriteAsJsonAsync(data);
        }

        try
        {
            if ("http://" + request.Host.Value != origin ||
                (request.Headers.TryGetValue("Origin", out var source) && source.ToString() != origin) ||
                request.Headers["Sec-Fetch-Site"].ToString() is "cross-site" or "same-site")
                throw new RequestError(403, "Open Peek from the system tray.");
            string path = request.Path.Value ?? "";
            bool get = HttpMethods.IsGet(request.Method);
            if (!get && !HttpMethods.IsPost(request.Method)) throw new RequestError(405, "Unsupported method.");
            string key = request.Headers["X-Peek"].ToString();
            if (path == "/api/session" && !get && sessions.Exchange(key) is { } token)
            {
                await Reply(200, new { session = token });
                return;
            }
            if ((path.StartsWith("/api/", StringComparison.Ordinal) || path.StartsWith("/photo/", StringComparison.Ordinal))
                && !sessions.Valid(key, request.Headers["X-Peek-Active"].ToString() == "1"))
                throw new RequestError(401, "Reopen Peek from the system tray to reconnect.");
            if (path == "/api/lock" && !get)
            {
                sessions.Close(key);
                await Reply(200, new { ok = true });
                return;
            }
            if (path is "/api/prompt" or "/api/peeks")
            {
                if (path == "/api/prompt")
                {
                    await Reply(200, archive.State(DateTimeOffset.Now, start: !get));
                    return;
                }
                if (get) { await Reply(200, archive.List()); return; }
                if (!request.HasJsonContentType()) throw new RequestError(415, "Expected JSON.");
                using var doc = await JsonDocument.ParseAsync(request.Body, cancellationToken: context.RequestAborted);
                var result = archive.Save(doc.RootElement, DateTimeOffset.Now);
                await Reply(result.Status, result.Body);
                return;
            }
            if (get && path.StartsWith("/photo/", StringComparison.Ordinal) && archive.Photo(path) is { } image)
            {
                response.ContentType = "image/jpeg";
                await response.Body.WriteAsync(image);
                return;
            }
            if (get && files.TryGetValue(path == "/" ? "/index.html" : path, out var resource))
            {
                response.ContentType = resource.Type;
                await response.SendFileAsync(resource.Path);
                return;
            }
            throw new RequestError(404, "Not found.");
        }
        catch (RequestError e) { await Reply(e.Status, new { error = e.Message }); }
        catch (CryptographicException) { await Reply(500, new { error = "Couldn’t unlock a memory. Check your Windows account and archive files." }); }
        catch (JsonException) { await Reply(400, new { error = "Couldn’t read this request." }); }
        catch (BadHttpRequestException e) { await Reply(e.StatusCode, new { error = "Check the size of your photos." }); }
        catch (Exception e) when (!response.HasStarted && (e is IOException || e is UnauthorizedAccessException))
        {
            await Reply(500, new { error = "Check access and free space on this PC." });
        }
    }

    public async ValueTask DisposeAsync()
    {
        Revoke();
        if (server == null) return;
        using var stop = new CancellationTokenSource(TimeSpan.FromSeconds(3));
        try { await server.StopAsync(stop.Token).ConfigureAwait(false); }
        finally { await server.DisposeAsync().ConfigureAwait(false); }
    }
}
