@page Services_Cloud_HumanConfidence Deploy Human Confidence with the cloud

This guide puts a gate in front of the pages you choose. Before your server sends one of them, it gets Human Confidence for the visitor from the 51Degrees cloud and decides what to send. The worked example gates a retailer's product pages and price API, and the same gate suits a publisher's articles, a listing site's search results, a sign-up form, or any API that serves one person at a time.

You'll need one server file in C#, Java, PHP, Node.js, Python, Go, or Rust, plus two keys, a Resource Key for the page and a License Key for the server. The License Key has to be valid for Human Confidence. A free License Key won't work, because Human Confidence starts at Pro. There's no 51Degrees package to install on the server.

You can do this two ways. Use the first, in step 1, which works on almost any host. In that route the page runs the 51Degrees script and your server redeems what the script returns. The second is for hosts whose edge reports the visitor's JA4 and HTTP/2 settings, and it's described after step 1.

If you'd rather see how much of your traffic is people before you change what anyone gets, start with @ref HumanConfidence_Analytics.

**Get a License Key with Human Confidence:** [buy the Pro plan online](https://51degrees.com/referrer?url=https%3A%2F%2F51degrees-eu.chargifypay.com%2Fsubscribe%2Fsby5q4mtwdrd%2Fpro-monthly&conversion=SignUp) for the cloud service, or [talk to us](https://51degrees.com/contact-us) about the Bespoke plan to run it on your own servers in a Docker container. [Compare plans](https://51degrees.com/pricing).

# How it works

1. When a visitor first asks for a protected page, your server sends a short holding page instead. The holding page loads the 51Degrees script with your Resource Key, which gives it a sealed value. The server makes a random value for each session, and the script request carries it, so the sealed value belongs to that session. The page posts the sealed value to your server and reloads.
2. Your server redeems the sealed value with the cloud, using your License Key, and sends the session's value with it. A sealed value made for another session doesn't redeem. Human Confidence comes back as High, Medium, or Low. The License Key stays on your server and never goes in a page.
3. The server keeps the answer in the session for 30 minutes.
4. The server serves the page for High. In the examples Medium goes to a challenge and Low to a page about licensing your data, which you change to suit your site. The decision is made on the server, and only a value the cloud redeems counts.

# Step 1. Check the visitor in the page and decide on your server

First, [create a Resource Key from this link](https://51degrees.com/configure/AQRVdgJ-fPDE5gU130g). It opens with the properties Human Confidence needs already ticked. Add the License Key from your plan. See @ref Services_Cloud_ResourceKeys for more. The key sits in your holding page where anyone can read it, so limit it to your own domains. Otherwise someone else could use it and spend your requests.

1. The first time a session asks for a protected page, the server sends a holding page with `Cache-Control: no-store`. The server also makes a random value for the session and keeps it in the session. The page loads `%https://cloud.51degrees.com/api/v4/RESOURCE_KEY.js?transaction=VALUE`, with your Resource Key in place of `RESOURCE_KEY` and the session's value in place of `VALUE`. When the script completes, the page posts `derived.humanconfidence`, the sealed value, to `/human-check` on your server as `humanconfidence`, and reloads. If the script hasn't completed after 10 seconds, the page posts an empty value and reloads.
2. The server takes the session's value out of the session, so it's used once, and posts it as `transaction` with the sealed value as `sealedResult` to `%https://cloud.51degrees.com/api/v4/hc/redeem`, with your License Key in the `X-51D-License-Key` header. A JSON answer whose `status` is `success` gives `humanConfidence`, which is High, Medium, or Low. A sealed value made for another session doesn't redeem, and counts as Medium. The server keeps the answer in the session for 30 minutes.
3. Every later request for a protected page or API uses the kept value. When it's more than 30 minutes old, a page sends the holding page again, and the API refuses the call.

It's fine for the Resource Key to be in a page, because that's what it's made for. The License Key is different. It goes in a request header and stays on your server, so don't put it in a URL or in a page. The examples read both keys from the `_51DEGREES_RESOURCE_KEY` and `_51DEGREES_LICENSE_KEY` environment variables. With `_51DEGREES_GA4_MEASUREMENT_ID` and `_51DEGREES_GA4_API_SECRET` set as well, they also send each level to Google Analytics 4, as @ref Integrations_GoogleAnalytics describes.

Things to check when you adapt the code:

- The server takes a sealed value of up to 16384 bytes. It doesn't send a larger one to the cloud, and counts the visitor as Medium. It treats an empty value the same way. A sealed value from a session that has no random value is never sent either, and counts as Medium.
- Unless the cloud gives a JSON answer with `status` set to `success`, the visitor counts as Medium. An error status counts as Medium too, and so does an answer that isn't JSON.
- When the cloud can't be reached, or takes more than 2 seconds to answer, the visitor counts as Medium.
- The example price API only answers sessions that are High, so it refuses calls until a check has worked.

@startsnippets
@showsnippet{dotnet,C#}
@showsnippet{java,Java}
@showsnippet{php,PHP}
@showsnippet{node,Node.js}
@showsnippet{python,Python}
@showsnippet{go,Go}
@showsnippet{rust,Rust}
@defaultsnippet{Choose a language to see the server code.}
@startsnippet{dotnet}
This needs the .NET 10 SDK and no packages. Make a web project, put this in its `Program.cs`, then run it with your keys.

```bash
dotnet new web -o HumanConfidenceGate
cd HumanConfidenceGate
_51DEGREES_RESOURCE_KEY=YOUR_RESOURCE_KEY _51DEGREES_LICENSE_KEY=YOUR_LICENSE_KEY dotnet run
```

```cs
// A Human Confidence gate in front of a retailer's product pages and price
// API, using only ASP.NET Core. Run it, then open
// http://localhost:5151/products/1
//
//   _51DEGREES_RESOURCE_KEY=... _51DEGREES_LICENSE_KEY=... dotnet run
//
// Environment variables:
//   _51DEGREES_RESOURCE_KEY        goes in the holding page
//   _51DEGREES_LICENSE_KEY         stays on the server, and redeems
//   _51DEGREES_CLOUD_ENDPOINT      the API base, ending /api/v4/
//   _51DEGREES_EXAMPLE_HTTP_PORTS  the port, 5151 unless set
//   _51DEGREES_GA4_MEASUREMENT_ID  your GA4 measurement ID, G-..., to send
//                                  Human Confidence to Google Analytics
//   _51DEGREES_GA4_API_SECRET      a Measurement Protocol API secret for
//                                  that stream, which stays on the server
//   _51DEGREES_GA4_ENDPOINT        GA4's collect address, unless set
using System.Collections.Concurrent;
using System.Globalization;
using System.Net.Http.Headers;
using System.Security.Cryptography;
using System.Text;
using System.Text.Json;
using System.Text.RegularExpressions;
using Microsoft.AspNetCore.Http.Features;

var api = (Environment.GetEnvironmentVariable("_51DEGREES_CLOUD_ENDPOINT")
    is { Length: > 0 } endpoint ? endpoint
    : "https://cloud.51degrees.com/api/v4/").TrimEnd('/') + "/";
// Stays on the server.
var license = Environment.GetEnvironmentVariable("_51DEGREES_LICENSE_KEY") ?? "";
// Goes in the page.
var resource = Environment.GetEnvironmentVariable("_51DEGREES_RESOURCE_KEY") ?? "";
var port = int.Parse((Environment.GetEnvironmentVariable(
    "_51DEGREES_EXAMPLE_HTTP_PORTS") is { Length: > 0 } ports ? ports
    : "5151").Split(',')[0]);
const int KeepMinutes = 30; // check again after 30 minutes
const int TimeoutSeconds = 2; // a slow cloud can't hold up the website longer
const int MaxSealedBytes = 16384; // larger than any sealed value, never sent
const int MaxFormBytes = 65536; // the most of a form body that is read
var ga4Id = Environment.GetEnvironmentVariable(
    "_51DEGREES_GA4_MEASUREMENT_ID") ?? "";
// Stays on the server.
var ga4Secret = Environment.GetEnvironmentVariable(
    "_51DEGREES_GA4_API_SECRET") ?? "";
// Google's validation server, /debug/mp/collect, answers with what is wrong
// with an event and collects nothing.
var ga4Endpoint = Environment.GetEnvironmentVariable("_51DEGREES_GA4_ENDPOINT")
    is { Length: > 0 } collect ? collect
    : "https://www.google-analytics.com/mp/collect";

var cloud = new HttpClient { Timeout = TimeSpan.FromSeconds(TimeoutSeconds) };

// Redeems a sealed value with the cloud, for the session's transaction.
// Returns High, Medium or Low. Medium when the cloud can't be reached or
// doesn't answer in 2 seconds.
async Task<string> Redeem(string sealedValue, string? transaction)
{
    // An empty or oversized value is never sent, and counts as Medium. So is
    // a value from a session with no transaction, which can't be tied to it.
    if (sealedValue.Length == 0
        || Encoding.UTF8.GetByteCount(sealedValue) > MaxSealedBytes
        || string.IsNullOrEmpty(transaction))
    {
        return "Medium";
    }
    using var request = new HttpRequestMessage(
        HttpMethod.Post, api + "hc/redeem")
    {
        // The cloud redeems the value only for the transaction it was made
        // for.
        Content = new FormUrlEncodedContent(new Dictionary<string, string>
        {
            ["sealedResult"] = sealedValue,
            ["transaction"] = transaction,
        }),
    };
    // The License Key goes in a header, never the URL or the page.
    request.Headers.Add("X-51D-License-Key", license);
    HttpResponseMessage response;
    try
    {
        response = await cloud.SendAsync(request);
    }
    catch (Exception e) when (e is HttpRequestException or TaskCanceledException)
    {
        // The cloud couldn't be reached in time, so the value is Medium.
        return "Medium";
    }
    using (response)
    {
        // An error status counts as Medium.
        if (response.IsSuccessStatusCode == false)
        {
            return "Medium";
        }
        try
        {
            using var json = JsonDocument.Parse(
                await response.Content.ReadAsStringAsync());
            var root = json.RootElement;
            // Any status other than success counts as Medium.
            return root.ValueKind == JsonValueKind.Object
                && root.TryGetProperty("status", out var status)
                && status.ValueKind == JsonValueKind.String
                && status.GetString() == "success"
                && root.TryGetProperty("humanConfidence", out var level)
                && level.ValueKind == JsonValueKind.String
                && level.GetString() is "High" or "Medium" or "Low"
                ? level.GetString()!
                : "Medium";
        }
        catch (JsonException)
        {
            // An answer that isn't JSON counts as Medium.
            return "Medium";
        }
    }
}

// Sends the level to GA4 as the page's own event, fod, through the
// Measurement Protocol, so it joins the visitor's visit. It sends only when
// both GA4 settings are set and the page sent its GA4 client ID.
async Task SendToGa4(string answer, string? clientId, string? sessionId)
{
    if (ga4Id.Length == 0 || ga4Secret.Length == 0
        || Regex.IsMatch(clientId ?? "", @"^[A-Za-z0-9_.-]{1,100}\z") == false)
    {
        return;
    }
    var parameters = new Dictionary<string, object>
    {
        ["derived_humanconfidence"] = answer,
    };
    // The session ID joins the event to the visit the page's tag started.
    if (Regex.IsMatch(sessionId ?? "", @"^[0-9]{1,15}\z"))
    {
        parameters["session_id"] =
            long.Parse(sessionId!, CultureInfo.InvariantCulture);
    }
    using var request = new HttpRequestMessage(HttpMethod.Post, ga4Endpoint
        + "?measurement_id=" + Uri.EscapeDataString(ga4Id)
        + "&api_secret=" + Uri.EscapeDataString(ga4Secret))
    {
        Content = new StringContent(JsonSerializer.Serialize(new
        {
            client_id = clientId,
            events = new[] { new { name = "fod", @params = parameters } },
        })),
    };
    request.Content.Headers.ContentType =
        new MediaTypeHeaderValue("application/json");
    HttpResponseMessage response;
    try
    {
        response = await cloud.SendAsync(request);
    }
    catch (Exception e) when (e is HttpRequestException or TaskCanceledException)
    {
        // The error's text can hold the URL, and so the API secret, so only
        // its kind is logged.
        Console.Error.WriteLine($"GA4: {e.GetType().Name}");
        return;
    }
    using (response)
    {
        // GA4 answers with no body. Its validation server answers with what
        // is wrong with the event, if anything.
        var text = await response.Content.ReadAsStringAsync();
        if (response.IsSuccessStatusCode == false || text.Length > 0)
        {
            Console.WriteLine($"GA4: {(int)response.StatusCode} {text}");
        }
    }
}

// The page an unchecked session gets. It loads the 51Degrees script with
// the Resource Key and the session's transaction value, posts the sealed
// value to /human-check, with the page's GA4 client ID and session ID when
// GA4 is set up, and reloads.
string HoldingPage(string transaction)
{
    // Your Google tag, with no page view for this holding page.
    var tag = ga4Id.Length > 0 ? $$"""
<script async src="https://www.googletagmanager.com/gtag/js?id={{Uri.EscapeDataString(ga4Id)}}"></script>
<script>
window.dataLayer = window.dataLayer || [];
function gtag() { dataLayer.push(arguments); }
gtag('js', new Date());
gtag('config', {{JsonSerializer.Serialize(ga4Id)}}, { send_page_view: false });
</script>

""" : "";
    return $$"""
<!doctype html>
<html lang="en"><head><meta charset="utf-8"><title>One moment</title></head>
<body><p>One moment, please.</p>
{{tag}}<script src="{{api}}{{Uri.EscapeDataString(resource)}}.js?transaction={{Uri.EscapeDataString(transaction)}}"></script>
<script>
var GA4 = {{JsonSerializer.Serialize(ga4Id)}};
var sent = false;
function send(value) {
  if (sent) return;
  sent = true;
  var body = 'humanconfidence=' + encodeURIComponent(value || '');
  var posted = false;
  function post() {
    if (posted) return;
    posted = true;
    fetch('/human-check', {
      method: 'POST',
      headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
      body: body
    }).finally(function () { location.reload(); });
  }
  if (!GA4 || typeof gtag === 'undefined') return post();
  // The GA4 client ID and session ID go with the sealed value, so the
  // server's event joins this visit. A blocked tag never answers, so the
  // page posts without them after a second.
  var asked = 0;
  function got(name) {
    return function (id) {
      if (id) body += '&' + name + '=' + encodeURIComponent(id);
      if (++asked === 2) post();
    };
  }
  gtag('get', GA4, 'client_id', got('ga_client_id'));
  gtag('get', GA4, 'session_id', got('ga_session_id'));
  setTimeout(post, 1000);
}
// If the script hasn't completed after 10 seconds, carry on without it.
setTimeout(function () { send(''); }, 10000);
if (typeof fod !== 'undefined') {
  fod.complete(function (data) {
    send(data.derived && data.derived.humanconfidence);
  });
}
</script></body></html>
""";
}

// Each session is kept on the server, under a random id in its cookie.
var sessions = new ConcurrentDictionary<string, Session>();

// The request's session, or a new one with a cookie set on the response.
Session SessionOf(HttpContext context)
{
    if (context.Request.Cookies.TryGetValue("sid", out var id)
        && sessions.TryGetValue(id, out var known))
    {
        return known;
    }
    var fresh = RandomHex();
    var session = new Session();
    sessions[fresh] = session;
    context.Response.Cookies.Append("sid", fresh, new CookieOptions
    {
        Path = "/",
        HttpOnly = true,
        SameSite = SameSiteMode.Lax,
    });
    return session;
}

// 32 random bytes, as hex.
static string RandomHex() =>
    Convert.ToHexString(RandomNumberGenerator.GetBytes(32)).ToLowerInvariant();

// The visitor's IP address. Behind a load balancer or CDN, take it from the
// header yours sets instead.
static string IpOf(HttpContext context) =>
    context.Connection.RemoteIpAddress?.ToString() ?? "";

// The session's answer, if it's still fresh and was given for this IP
// address. Otherwise null, and the session counts as unchecked.
static Human? Checked(Session session, HttpContext context) =>
    session.Human is { } human && human.Until > DateTimeOffset.UtcNow
        && human.Ip == IpOf(context)
        ? human
        : null;

// Sends an answer.
static Task Send(HttpResponse response, int status, string body,
    params (string Name, string Value)[] headers)
{
    response.StatusCode = status;
    response.ContentType = "text/html; charset=utf-8";
    foreach (var (name, value) in headers)
    {
        response.Headers[name] = value;
    }
    // A 204 answer has no body, so nothing is written for an empty one.
    return body.Length == 0 ? Task.CompletedTask : response.WriteAsync(body);
}

// Reads a form body of up to 64 KB. Anything else reads as an empty form.
static async Task<IFormCollection> FormOf(HttpRequest request)
{
    try
    {
        return request.HasFormContentType
            ? await request.ReadFormAsync(
                new FormOptions { ValueLengthLimit = MaxFormBytes })
            : FormCollection.Empty;
    }
    catch (InvalidDataException)
    {
        return FormCollection.Empty;
    }
}

// Printed when the server starts, with links to follow up.
const string FindOutMore = """
Find out more:
	The Pipeline API: https://github.com/51Degrees/51degrees-dotnet/tree/main/pipeline
	This gate, explained: https://51degrees.com/documentation/_services__cloud__human_confidence.html
	Human Confidence quick start: https://51degrees.com/documentation/_human_confidence__quickstart.html
	Contact us: https://51degrees.com/contact-us
""";

var builder = WebApplication.CreateBuilder(args);
builder.WebHost.UseUrls($"http://localhost:{port}");
// Only warnings and errors from ASP.NET Core, so the gate's own lines show.
builder.Logging.AddFilter("Microsoft", LogLevel.Warning);
var app = builder.Build();

app.Run(async context =>
{
    var session = SessionOf(context);
    var request = context.Request;
    var path = request.Path.Value ?? "";

    // The holding page posts the sealed value here.
    if (HttpMethods.IsPost(request.Method) && path == "/human-check")
    {
        var form = await FormOf(request);
        var sealedValue = form["humanconfidence"].ToString();
        // Take the transaction value out of the session, so it's used once.
        var transaction = session.Transaction;
        session.Transaction = null;
        var answer = await Redeem(sealedValue, transaction);
        if (answer == "Low")
        {
            Console.WriteLine($"Low: {IpOf(context)} {request.Headers.UserAgent}");
        }
        session.Human = new Human(answer,
            DateTimeOffset.UtcNow.AddMinutes(KeepMinutes), IpOf(context));
        await SendToGa4(answer, form["ga_client_id"].FirstOrDefault(),
            form["ga_session_id"].FirstOrDefault());
        await Send(context.Response, 204, "");
        return;
    }

    // Pages for people. Unchecked sessions get the holding page first.
    if (HttpMethods.IsGet(request.Method)
        && Regex.IsMatch(path, "^/products/[^/]+$"))
    {
        var human = Checked(session, context);
        if (human == null)
        {
            // A random value ties the sealed value the page gets to this
            // session.
            session.Transaction ??= RandomHex();
            await Send(context.Response, 200, HoldingPage(session.Transaction),
                ("Cache-Control", "no-store"));
            return;
        }
        if (human.Answer == "High")
        {
            await Send(context.Response, 200, "Product page with prices");
            return;
        }
        await Send(context.Response, 302, "", ("Location",
            human.Answer == "Low" ? "/automated-access" : "/challenge"));
        return;
    }

    // APIs answer only sessions the gate has let in.
    if (HttpMethods.IsGet(request.Method)
        && Regex.IsMatch(path, "^/api/prices/[^/]+$"))
    {
        if (Checked(session, context)?.Answer != "High")
        {
            await Send(context.Response, 403, "");
            return;
        }
        await Send(context.Response, 200,
            JsonSerializer.Serialize(new { price = 19.99 }),
            ("Content-Type", "application/json"));
        return;
    }
    if (HttpMethods.IsGet(request.Method) && path == "/challenge")
    {
        await Send(context.Response, 200,
            "Your CAPTCHA, sign-in, or notice goes here.");
        return;
    }
    if (HttpMethods.IsGet(request.Method) && path == "/automated-access")
    {
        await Send(context.Response, 200, "This page is for people. To use "
            + "our prices in software, ask us about a data license.");
        return;
    }
    await Send(context.Response, 404, "Not found");
});

app.Lifetime.ApplicationStarted.Register(() =>
{
    Console.WriteLine($"Open http://localhost:{port}/products/1");
    Console.WriteLine(FindOutMore);
});
app.Run();

// What the server keeps for each session.
class Session
{
    // The transaction value the holding page was given, until it's used.
    public string? Transaction { get; set; }
    // The answer, once the session has been checked.
    public Human? Human { get; set; }
}

// An answer, kept until a time, for the IP address it was given for.
record Human(string Answer, DateTimeOffset Until, string Ip);
```
@endsnippet
@startsnippet{java}
This needs Java 11 or later and the `org.json` library. Save it as `HumanConfidenceGate.java`, download `json-20231013.jar` from Maven Central into the same folder, then run it with your keys.

```bash
_51DEGREES_RESOURCE_KEY=YOUR_RESOURCE_KEY _51DEGREES_LICENSE_KEY=YOUR_LICENSE_KEY java -cp json-20231013.jar HumanConfidenceGate.java
```

```java
// A Human Confidence gate in front of a retailer's product pages and price
// API, using the JDK's own HTTP server and org.json. Run it, then open
// http://localhost:5151/products/1
//
//   _51DEGREES_RESOURCE_KEY=... _51DEGREES_LICENSE_KEY=... \
//     java -cp json-20231013.jar HumanConfidenceGate.java
//
// Environment variables:
//   _51DEGREES_RESOURCE_KEY        goes in the holding page
//   _51DEGREES_LICENSE_KEY         stays on the server, and redeems
//   _51DEGREES_CLOUD_ENDPOINT      the API base, ending /api/v4/
//   _51DEGREES_EXAMPLE_HTTP_PORTS  the port, 5151 unless set
//   _51DEGREES_GA4_MEASUREMENT_ID  your GA4 measurement ID, G-..., to send
//                                  Human Confidence to Google Analytics
//   _51DEGREES_GA4_API_SECRET      a Measurement Protocol API secret for
//                                  that stream, which stays on the server
//   _51DEGREES_GA4_ENDPOINT        GA4's collect address, unless set
package fiftyone.devicedetection.examples.web;

import com.sun.net.httpserver.HttpExchange;
import com.sun.net.httpserver.HttpServer;
import org.json.JSONException;
import org.json.JSONObject;

import java.io.ByteArrayOutputStream;
import java.io.IOException;
import java.io.InputStream;
import java.io.OutputStream;
import java.io.UnsupportedEncodingException;
import java.net.HttpURLConnection;
import java.net.InetAddress;
import java.net.InetSocketAddress;
import java.net.URI;
import java.net.URLDecoder;
import java.net.URLEncoder;
import java.nio.charset.StandardCharsets;
import java.security.SecureRandom;
import java.util.HashMap;
import java.util.Map;
import java.util.concurrent.ConcurrentHashMap;
import java.util.concurrent.Executors;
import java.util.regex.Matcher;
import java.util.regex.Pattern;

public class HumanConfidenceGate {

    static final String CLOUD = env("_51DEGREES_CLOUD_ENDPOINT",
            "https://cloud.51degrees.com/api/v4/").replaceAll("/+$", "") + "/";
    static final String LICENSE =
            env("_51DEGREES_LICENSE_KEY", ""); // stays on the server
    static final String RESOURCE =
            env("_51DEGREES_RESOURCE_KEY", ""); // goes in the page
    static final int PORT = Integer.parseInt(
            env("_51DEGREES_EXAMPLE_HTTP_PORTS", "5151").split(",")[0].trim());
    static final long KEEP_MS = 30L * 60 * 1000; // check again after 30 minutes
    static final int TIMEOUT_MS = 2000; // a slow cloud can't hold up the website longer
    static final int MAX_SEALED = 16384; // larger than any sealed value, never sent
    static final String GA4_ID = env("_51DEGREES_GA4_MEASUREMENT_ID", "");
    static final String GA4_SECRET =
            env("_51DEGREES_GA4_API_SECRET", ""); // server only
    // Google's validation server, /debug/mp/collect, answers with what is wrong
    // with an event and collects nothing.
    static final String GA4_ENDPOINT = env("_51DEGREES_GA4_ENDPOINT",
            "https://www.google-analytics.com/mp/collect");

    /**
     * Redeems a sealed value with the cloud, for the session's transaction.
     *
     * @param sealed the sealed value the page sent
     * @param transaction the session's transaction value, or null
     * @return High, Medium or Low. Medium when the cloud can't be reached or
     * doesn't answer in 2 seconds
     */
    static String redeem(String sealed, String transaction) {
        // An empty or oversized value is never sent, and counts as Medium. So is
        // a value from a session with no transaction, which can't be tied to it.
        if (sealed == null || sealed.isEmpty()
                || sealed.getBytes(StandardCharsets.UTF_8).length > MAX_SEALED
                || transaction == null) {
            return "Medium";
        }
        String text = null;
        try {
            HttpURLConnection connection = (HttpURLConnection)
                    URI.create(CLOUD + "hc/redeem").toURL().openConnection();
            connection.setConnectTimeout(TIMEOUT_MS);
            connection.setReadTimeout(TIMEOUT_MS);
            connection.setRequestMethod("POST");
            connection.setDoOutput(true);
            // The License Key goes in a header, never the URL or the page.
            connection.setRequestProperty("X-51D-License-Key", LICENSE);
            connection.setRequestProperty("Content-Type",
                    "application/x-www-form-urlencoded");
            // The cloud redeems the value only for the transaction it was made for.
            String body = "sealedResult=" + URLEncoder.encode(sealed, "UTF-8")
                    + "&transaction=" + URLEncoder.encode(transaction, "UTF-8");
            try (OutputStream out = connection.getOutputStream()) {
                out.write(body.getBytes(StandardCharsets.UTF_8));
            }
            if (connection.getResponseCode() / 100 == 2) {
                text = readAll(connection.getInputStream());
            }
        } catch (IOException e) {
            // The cloud couldn't be reached in time, so the value is Medium.
            return "Medium";
        }
        // An error status counts as Medium.
        if (text == null) {
            return "Medium";
        }
        try {
            JSONObject json = new JSONObject(text);
            String level = json.optString("humanConfidence");
            // Any status other than success counts as Medium.
            return "success".equals(json.opt("status"))
                    && level.matches("High|Medium|Low")
                    ? level
                    : "Medium";
        } catch (JSONException e) {
            // An answer that isn't JSON counts as Medium.
            return "Medium";
        }
    }

    /**
     * Sends the level to GA4 as the page's own event, fod, through the
     * Measurement Protocol, so it joins the visitor's visit. It sends only when
     * both GA4 settings are set and the page sent its GA4 client ID.
     *
     * @param answer High, Medium or Low
     * @param clientId the page's GA4 client ID, or null
     * @param sessionId the page's GA4 session ID, or null
     */
    static void sendToGa4(String answer, String clientId, String sessionId) {
        if (GA4_ID.isEmpty() || GA4_SECRET.isEmpty() || clientId == null
                || clientId.matches("[A-Za-z0-9_.-]{1,100}") == false) {
            return;
        }
        String params = "{\"derived_humanconfidence\":" + JSONObject.quote(answer);
        // The session ID joins the event to the visit the page's tag started.
        if (sessionId != null && sessionId.matches("[0-9]{1,15}")) {
            params += ",\"session_id\":" + Long.parseLong(sessionId);
        }
        String body = "{\"client_id\":" + JSONObject.quote(clientId)
                + ",\"events\":[{\"name\":\"fod\",\"params\":" + params + "}}]}";
        try {
            HttpURLConnection connection = (HttpURLConnection) URI.create(
                    GA4_ENDPOINT
                    + "?measurement_id=" + encode(GA4_ID)
                    + "&api_secret=" + encode(GA4_SECRET)).toURL().openConnection();
            connection.setConnectTimeout(TIMEOUT_MS);
            connection.setReadTimeout(TIMEOUT_MS);
            connection.setRequestMethod("POST");
            connection.setDoOutput(true);
            connection.setRequestProperty("Content-Type", "application/json");
            try (OutputStream out = connection.getOutputStream()) {
                out.write(body.getBytes(StandardCharsets.UTF_8));
            }
            int status = connection.getResponseCode();
            InputStream in = status / 100 == 2
                    ? connection.getInputStream()
                    : connection.getErrorStream();
            // GA4 answers with no body. Its validation server answers with what is
            // wrong with the event, if anything.
            String text = in == null ? "" : readAll(in);
            if (status / 100 != 2 || text.isEmpty() == false) {
                System.out.println("GA4: " + status + " " + text);
            }
        } catch (IOException | IllegalArgumentException e) {
            // The error's text can hold the URL, and so the API secret, so only
            // its kind is logged.
            System.err.println("GA4: " + e.getClass().getSimpleName());
        }
    }

    /**
     * The page an unchecked session gets. It loads the 51Degrees script with
     * the Resource Key and the session's transaction value, posts the sealed
     * value to /human-check, with the page's GA4 client ID and session ID when
     * GA4 is set up, and reloads.
     *
     * @param transaction the session's transaction value
     * @return the page
     */
    static String holdingPage(String transaction) {
        // Your Google tag, with no page view for this holding page.
        String tag = GA4_ID.isEmpty() ? "" :
                "<script async src=\"https://www.googletagmanager.com/gtag/js?id=" + encode(GA4_ID) + "\"></script>\n"
                + "<script>\n"
                + "window.dataLayer = window.dataLayer || [];\n"
                + "function gtag() { dataLayer.push(arguments); }\n"
                + "gtag('js', new Date());\n"
                + "gtag('config', " + JSONObject.quote(GA4_ID) + ", { send_page_view: false });\n"
                + "</script>\n";
        return "<!doctype html>\n"
                + "<html lang=\"en\"><head><meta charset=\"utf-8\"><title>One moment</title></head>\n"
                + "<body><p>One moment, please.</p>\n"
                + tag + "<script src=\"" + CLOUD + encode(RESOURCE) + ".js?transaction=" + encode(transaction) + "\"></script>\n"
                + "<script>\n"
                + "var GA4 = " + JSONObject.quote(GA4_ID) + ";\n"
                + "var sent = false;\n"
                + "function send(value) {\n"
                + "  if (sent) return;\n"
                + "  sent = true;\n"
                + "  var body = 'humanconfidence=' + encodeURIComponent(value || '');\n"
                + "  var posted = false;\n"
                + "  function post() {\n"
                + "    if (posted) return;\n"
                + "    posted = true;\n"
                + "    fetch('/human-check', {\n"
                + "      method: 'POST',\n"
                + "      headers: { 'Content-Type': 'application/x-www-form-urlencoded' },\n"
                + "      body: body\n"
                + "    }).finally(function () { location.reload(); });\n"
                + "  }\n"
                + "  if (!GA4 || typeof gtag === 'undefined') return post();\n"
                + "  // The GA4 client ID and session ID go with the sealed value, so the\n"
                + "  // server's event joins this visit. A blocked tag never answers, so the\n"
                + "  // page posts without them after a second.\n"
                + "  var asked = 0;\n"
                + "  function got(name) {\n"
                + "    return function (id) {\n"
                + "      if (id) body += '&' + name + '=' + encodeURIComponent(id);\n"
                + "      if (++asked === 2) post();\n"
                + "    };\n"
                + "  }\n"
                + "  gtag('get', GA4, 'client_id', got('ga_client_id'));\n"
                + "  gtag('get', GA4, 'session_id', got('ga_session_id'));\n"
                + "  setTimeout(post, 1000);\n"
                + "}\n"
                + "// If the script hasn't completed after 10 seconds, carry on without it.\n"
                + "setTimeout(function () { send(''); }, 10000);\n"
                + "if (typeof fod !== 'undefined') {\n"
                + "  fod.complete(function (data) {\n"
                + "    send(data.derived && data.derived.humanconfidence);\n"
                + "  });\n"
                + "}\n"
                + "</script></body></html>";
    }

    /** What the server keeps for each session. */
    static final class Session {
        /** The transaction value the holding page was given, until it's used. */
        String transaction;
        /** The answer, once the session has been checked. */
        volatile Human human;
    }

    /** An answer, kept until a time, for the IP address it was given for. */
    static final class Human {
        final String answer;
        final long until;
        final String ip;

        Human(String answer, long until, String ip) {
            this.answer = answer;
            this.until = until;
            this.ip = ip;
        }
    }

    // Each session is kept on the server, under a random id in its cookie.
    static final Map<String, Session> SESSIONS = new ConcurrentHashMap<>();
    static final Pattern SESSION_ID =
            Pattern.compile("(?:^|;\\s*)sid=([0-9a-f]{64})");
    static final SecureRandom RANDOM = new SecureRandom();

    /**
     * The request's session, or a new one with a cookie set on the response.
     *
     * @param exchange the request and its response
     * @return the session
     */
    static Session sessionOf(HttpExchange exchange) {
        String cookie = exchange.getRequestHeaders().getFirst("Cookie");
        Matcher id = SESSION_ID.matcher(cookie == null ? "" : cookie);
        if (id.find() && SESSIONS.containsKey(id.group(1))) {
            return SESSIONS.get(id.group(1));
        }
        String fresh = randomHex();
        Session session = new Session();
        SESSIONS.put(fresh, session);
        exchange.getResponseHeaders().add("Set-Cookie",
                "sid=" + fresh + "; Path=/; HttpOnly; SameSite=Lax");
        return session;
    }

    /**
     * 32 random bytes, as hex.
     *
     * @return the value
     */
    static String randomHex() {
        byte[] bytes = new byte[32];
        RANDOM.nextBytes(bytes);
        StringBuilder hex = new StringBuilder();
        for (byte b : bytes) {
            hex.append(String.format("%02x", b));
        }
        return hex.toString();
    }

    /**
     * The visitor's IP address. Behind a load balancer or CDN, take it from the
     * header yours sets instead.
     *
     * @param exchange the request
     * @return the address
     */
    static String ipOf(HttpExchange exchange) {
        return exchange.getRemoteAddress().getAddress().getHostAddress();
    }

    /**
     * The session's answer, if it's still fresh and was given for this IP
     * address. Otherwise null, and the session counts as unchecked.
     *
     * @param session the session
     * @param exchange the request
     * @return the answer
     */
    static Human checked(Session session, HttpExchange exchange) {
        Human human = session.human;
        return human != null && human.until > System.currentTimeMillis()
                && human.ip.equals(ipOf(exchange))
                ? human
                : null;
    }

    /**
     * Sends an answer.
     *
     * @param exchange the request and its response
     * @param status the status code
     * @param body the body
     * @param headers more headers, as name and value pairs
     * @throws IOException when the visitor has gone
     */
    static void send(HttpExchange exchange, int status, String body,
            String... headers) throws IOException {
        exchange.getResponseHeaders().set("Content-Type",
                "text/html; charset=utf-8");
        for (int i = 0; i + 1 < headers.length; i += 2) {
            exchange.getResponseHeaders().set(headers[i], headers[i + 1]);
        }
        byte[] bytes = body.getBytes(StandardCharsets.UTF_8);
        // An empty answer, such as a 204, has no body.
        exchange.sendResponseHeaders(status, bytes.length == 0 ? -1 : bytes.length);
        try (OutputStream out = exchange.getResponseBody()) {
            out.write(bytes);
        }
    }

    /**
     * Reads a form body of up to 64 KB. Anything else reads as an empty form.
     *
     * @param exchange the request
     * @return the fields by name
     * @throws IOException when the visitor has gone
     */
    static Map<String, String> formOf(HttpExchange exchange) throws IOException {
        Map<String, String> form = new HashMap<>();
        byte[] buffer = new byte[65537];
        int length = 0;
        InputStream in = exchange.getRequestBody();
        for (int count; length < buffer.length
                && (count = in.read(buffer, length, buffer.length - length)) > 0; ) {
            length += count;
        }
        if (length == buffer.length) {
            return form;
        }
        try {
            for (String pair : new String(buffer, 0, length,
                    StandardCharsets.UTF_8).split("&")) {
                int equals = pair.indexOf('=');
                if (equals > 0) {
                    form.put(URLDecoder.decode(pair.substring(0, equals), "UTF-8"),
                            URLDecoder.decode(pair.substring(equals + 1), "UTF-8"));
                }
            }
        } catch (IllegalArgumentException e) {
            form.clear();
        }
        return form;
    }

    /**
     * The text of a stream, read to its end.
     *
     * @param in the stream
     * @return the text
     * @throws IOException when the stream can't be read
     */
    static String readAll(InputStream in) throws IOException {
        try (InputStream stream = in) {
            ByteArrayOutputStream out = new ByteArrayOutputStream();
            byte[] buffer = new byte[8192];
            for (int count; (count = stream.read(buffer)) > 0; ) {
                out.write(buffer, 0, count);
            }
            return new String(out.toByteArray(), StandardCharsets.UTF_8);
        }
    }

    /**
     * Encodes a value for a URL.
     *
     * @param value the value
     * @return the encoded value
     */
    static String encode(String value) {
        try {
            return URLEncoder.encode(value, "UTF-8").replace("+", "%20");
        } catch (UnsupportedEncodingException e) {
            throw new IllegalStateException(e);
        }
    }

    /**
     * An environment variable, or a default when it's not set.
     *
     * @param name the variable's name
     * @param fallback the default
     * @return the value
     */
    static String env(String name, String fallback) {
        String value = System.getenv(name);
        return value == null || value.isEmpty() ? fallback : value;
    }

    // Printed when the server starts, with links to follow up.
    static final String FIND_OUT_MORE = String.join("\n",
            "Find out more:",
            "\tThe Pipeline API: https://github.com/51Degrees/51degrees-java/tree/main/pipeline",
            "\tThis gate, explained: https://51degrees.com/documentation/_services__cloud__human_confidence.html",
            "\tHuman Confidence quick start: https://51degrees.com/documentation/_human_confidence__quickstart.html",
            "\tContact us: https://51degrees.com/contact-us");

    /**
     * Answers one request.
     *
     * @param exchange the request and its response
     * @throws IOException when the visitor has gone
     */
    static void handle(HttpExchange exchange) throws IOException {
        Session session = sessionOf(exchange);
        String method = exchange.getRequestMethod();
        String path = exchange.getRequestURI().getPath();

        // The holding page posts the sealed value here.
        if (method.equals("POST") && path.equals("/human-check")) {
            Map<String, String> form = formOf(exchange);
            String sealed = form.getOrDefault("humanconfidence", "");
            // Take the transaction value out of the session, so it's used once.
            String transaction;
            synchronized (session) {
                transaction = session.transaction;
                session.transaction = null;
            }
            String answer = redeem(sealed, transaction);
            if (answer.equals("Low")) {
                System.out.println("Low: " + ipOf(exchange) + " "
                        + exchange.getRequestHeaders().getFirst("User-Agent"));
            }
            session.human = new Human(answer,
                    System.currentTimeMillis() + KEEP_MS, ipOf(exchange));
            sendToGa4(answer, form.get("ga_client_id"), form.get("ga_session_id"));
            send(exchange, 204, "");
            return;
        }

        // Pages for people. Unchecked sessions get the holding page first.
        if (method.equals("GET") && path.matches("/products/[^/]+")) {
            Human human = checked(session, exchange);
            if (human == null) {
                String transaction;
                synchronized (session) {
                    // A random value ties the sealed value the page gets to this session.
                    if (session.transaction == null) {
                        session.transaction = randomHex();
                    }
                    transaction = session.transaction;
                }
                send(exchange, 200, holdingPage(transaction),
                        "Cache-Control", "no-store");
                return;
            }
            if (human.answer.equals("High")) {
                send(exchange, 200, "Product page with prices");
                return;
            }
            send(exchange, 302, "", "Location",
                    human.answer.equals("Low") ? "/automated-access" : "/challenge");
            return;
        }

        // APIs answer only sessions the gate has let in.
        if (method.equals("GET") && path.matches("/api/prices/[^/]+")) {
            Human human = checked(session, exchange);
            if (human == null || human.answer.equals("High") == false) {
                send(exchange, 403, "");
                return;
            }
            send(exchange, 200, new JSONObject().put("price", 19.99).toString(),
                    "Content-Type", "application/json");
            return;
        }
        if (method.equals("GET") && path.equals("/challenge")) {
            send(exchange, 200, "Your CAPTCHA, sign-in, or notice goes here.");
            return;
        }
        if (method.equals("GET") && path.equals("/automated-access")) {
            send(exchange, 200, "This page is for people. To use our prices in "
                    + "software, ask us about a data license.");
            return;
        }
        send(exchange, 404, "Not found");
    }

    /**
     * Starts the server, which runs until the process is stopped.
     *
     * @param args not used
     * @throws IOException when the port can't be used
     */
    public static void main(String[] args) throws IOException {
        HttpServer server = HttpServer.create(new InetSocketAddress(
                InetAddress.getLoopbackAddress(), PORT), 0);
        server.createContext("/", HumanConfidenceGate::handle);
        // Each request on its own thread, so a slow cloud holds up only its own.
        server.setExecutor(Executors.newCachedThreadPool());
        server.start();
        System.out.println("Open http://localhost:" + PORT + "/products/1");
        System.out.println(FIND_OUT_MORE);
    }
}
```
@endsnippet
@startsnippet{php}
It needs no packages, and was tested with PHP 8.4. Save it as `HumanConfidenceGate.php`, then run it with your keys. It prints the address to open and starts PHP's own web server on this file.

```bash
_51DEGREES_RESOURCE_KEY=YOUR_RESOURCE_KEY _51DEGREES_LICENSE_KEY=YOUR_LICENSE_KEY php HumanConfidenceGate.php
```

```php
<?php
// A Human Confidence gate in front of a retailer's product pages and price
// API, using only PHP and its curl extension. Run it, then open
// http://localhost:5151/products/1
//
//   _51DEGREES_RESOURCE_KEY=... _51DEGREES_LICENSE_KEY=... \
//     php HumanConfidenceGate.php
//
// It starts PHP's built-in web server with this file as the router, as
// php -S localhost:5151 HumanConfidenceGate.php does.
//
// Environment variables:
//   _51DEGREES_RESOURCE_KEY        goes in the holding page
//   _51DEGREES_LICENSE_KEY         stays on the server, and redeems
//   _51DEGREES_CLOUD_ENDPOINT      the API base, ending /api/v4/
//   _51DEGREES_EXAMPLE_HTTP_PORTS  the port, 5151 unless set
//   _51DEGREES_GA4_MEASUREMENT_ID  your GA4 measurement ID, G-..., to send
//                                  Human Confidence to Google Analytics
//   _51DEGREES_GA4_API_SECRET      a Measurement Protocol API secret for
//                                  that stream, which stays on the server
//   _51DEGREES_GA4_ENDPOINT        GA4's collect address, unless set

define('CLOUD', rtrim(getenv('_51DEGREES_CLOUD_ENDPOINT') ?:
    'https://cloud.51degrees.com/api/v4/', '/') . '/');
define('LICENSE', (string) getenv('_51DEGREES_LICENSE_KEY')); // stays on the server
define('RESOURCE', (string) getenv('_51DEGREES_RESOURCE_KEY')); // goes in the page
define('PORT', (int) explode(',', getenv('_51DEGREES_EXAMPLE_HTTP_PORTS') ?: '5151')[0]);
const KEEP_SECONDS = 30 * 60; // check again after 30 minutes
const TIMEOUT_MS = 2000; // a slow cloud can't hold up the website longer
const MAX_SEALED = 16384; // larger than any sealed value, never sent
define('GA4_ID', (string) getenv('_51DEGREES_GA4_MEASUREMENT_ID'));
define('GA4_SECRET', (string) getenv('_51DEGREES_GA4_API_SECRET')); // server only
// Google's validation server, /debug/mp/collect, answers with what is wrong
// with an event and collects nothing.
define('GA4_ENDPOINT', getenv('_51DEGREES_GA4_ENDPOINT') ?:
    'https://www.google-analytics.com/mp/collect');

/**
 * Redeems a sealed value with the cloud, for the session's transaction.
 *
 * @param string $sealed the sealed value the page sent
 * @param string $transaction the session's transaction value, or ''
 * @return string High, Medium or Low. Medium when the cloud can't be
 * reached or doesn't answer in 2 seconds
 */
function redeem(string $sealed, string $transaction): string
{
    // An empty or oversized value is never sent, and counts as Medium. So is
    // a value from a session with no transaction, which can't be tied to it.
    if ($sealed === '' || strlen($sealed) > MAX_SEALED || $transaction === '') {
        return 'Medium';
    }
    $curl = curl_init(CLOUD . 'hc/redeem');
    curl_setopt_array($curl, [
        CURLOPT_POST => true,
        // The License Key goes in a header, never the URL or the page.
        CURLOPT_HTTPHEADER => ['X-51D-License-Key: ' . LICENSE],
        // The cloud redeems the value only for the transaction it was made for.
        CURLOPT_POSTFIELDS => http_build_query([
            'sealedResult' => $sealed,
            'transaction' => $transaction
        ]),
        CURLOPT_TIMEOUT_MS => TIMEOUT_MS,
        CURLOPT_NOSIGNAL => true,
        CURLOPT_RETURNTRANSFER => true
    ]);
    $body = curl_exec($curl);
    $status = curl_getinfo($curl, CURLINFO_RESPONSE_CODE);
    if (!is_string($body)) {
        // The cloud couldn't be reached in time, so the value is Medium.
        return 'Medium';
    }
    // An error status counts as Medium.
    if ($status < 200 || $status > 299) {
        return 'Medium';
    }
    $json = json_decode($body, true);

    // An answer that isn't JSON, or any status other than success, counts
    // as Medium.
    return is_array($json) && ($json['status'] ?? null) === 'success' &&
        in_array($json['humanConfidence'] ?? null, ['High', 'Medium', 'Low'], true)
        ? $json['humanConfidence']
        : 'Medium';
}

/**
 * Sends the level to GA4 as the page's own event, fod, through the
 * Measurement Protocol, so it joins the visitor's visit. It sends only when
 * both GA4 settings are set and the page sent its GA4 client ID.
 *
 * @param string $answer High, Medium or Low
 * @param mixed $clientId the page's GA4 client ID, if it sent one
 * @param mixed $sessionId the page's GA4 session ID, if it sent one
 */
function sendToGa4(string $answer, $clientId, $sessionId): void
{
    if (GA4_ID === '' || GA4_SECRET === '' || !is_string($clientId) ||
        preg_match('/^[A-Za-z0-9_.-]{1,100}\z/', $clientId) !== 1) {
        return;
    }
    $params = ['derived_humanconfidence' => $answer];
    // The session ID joins the event to the visit the page's tag started.
    if (is_string($sessionId) && preg_match('/^[0-9]{1,15}\z/', $sessionId) === 1) {
        $params['session_id'] = (int) $sessionId;
    }
    $curl = curl_init(GA4_ENDPOINT .
        '?measurement_id=' . rawurlencode(GA4_ID) .
        '&api_secret=' . rawurlencode(GA4_SECRET));
    curl_setopt_array($curl, [
        CURLOPT_POST => true,
        CURLOPT_HTTPHEADER => ['Content-Type: application/json'],
        CURLOPT_POSTFIELDS => json_encode([
            'client_id' => $clientId,
            'events' => [['name' => 'fod', 'params' => $params]]
        ]),
        CURLOPT_TIMEOUT_MS => TIMEOUT_MS,
        CURLOPT_NOSIGNAL => true,
        CURLOPT_RETURNTRANSFER => true
    ]);
    $body = curl_exec($curl);
    if (!is_string($body)) {
        // curl's error text can hold the URL, and so the API secret, so
        // only its kind is logged.
        error_log('GA4: ' . curl_strerror(curl_errno($curl)));

        return;
    }
    $status = curl_getinfo($curl, CURLINFO_RESPONSE_CODE);
    // GA4 answers with no body. Its validation server answers with what is
    // wrong with the event, if anything.
    if ($status < 200 || $status > 299 || $body !== '') {
        error_log("GA4: {$status} {$body}");
    }
}

/**
 * The page an unchecked session gets. It loads the 51Degrees script with
 * the Resource Key and the session's transaction value, posts the sealed
 * value to /human-check, with the page's GA4 client ID and session ID when
 * GA4 is set up, and reloads.
 *
 * @param string $transaction the session's transaction value
 * @return string the page
 */
function holdingPage(string $transaction): string
{
    $script = htmlspecialchars(CLOUD . rawurlencode(RESOURCE) . '.js?transaction=' .
        rawurlencode($transaction));
    $ga4 = json_encode(GA4_ID, JSON_HEX_TAG | JSON_HEX_AMP);
    // Your Google tag, with no page view for this holding page.
    $tag = '';
    if (GA4_ID !== '') {
        $gtag = htmlspecialchars('https://www.googletagmanager.com/gtag/js?id=' . rawurlencode(GA4_ID));
        $tag = <<<HTML
<script async src="{$gtag}"></script>
<script>
window.dataLayer = window.dataLayer || [];
function gtag() { dataLayer.push(arguments); }
gtag('js', new Date());
gtag('config', {$ga4}, { send_page_view: false });
</script>

HTML;
    }

    return <<<HTML
<!doctype html>
<html lang="en"><head><meta charset="utf-8"><title>One moment</title></head>
<body><p>One moment, please.</p>
{$tag}<script src="{$script}"></script>
<script>
var GA4 = {$ga4};
var sent = false;
function send(value) {
  if (sent) return;
  sent = true;
  var body = 'humanconfidence=' + encodeURIComponent(value || '');
  var posted = false;
  function post() {
    if (posted) return;
    posted = true;
    fetch('/human-check', {
      method: 'POST',
      headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
      body: body
    }).finally(function () { location.reload(); });
  }
  if (!GA4 || typeof gtag === 'undefined') return post();
  // The GA4 client ID and session ID go with the sealed value, so the
  // server's event joins this visit. A blocked tag never answers, so the
  // page posts without them after a second.
  var asked = 0;
  function got(name) {
    return function (id) {
      if (id) body += '&' + name + '=' + encodeURIComponent(id);
      if (++asked === 2) post();
    };
  }
  gtag('get', GA4, 'client_id', got('ga_client_id'));
  gtag('get', GA4, 'session_id', got('ga_session_id'));
  setTimeout(post, 1000);
}
// If the script hasn't completed after 10 seconds, carry on without it.
setTimeout(function () { send(''); }, 10000);
if (typeof fod !== 'undefined') {
  fod.complete(function (data) {
    send(data.derived && data.derived.humanconfidence);
  });
}
</script></body></html>
HTML;
}

/**
 * Each session is kept on the server, under a random id in its cookie. A
 * cookie naming no session the server keeps gets a new one.
 */
class Sessions extends SessionHandler implements SessionUpdateTimestampHandlerInterface
{
    public function create_sid(): string
    {
        return bin2hex(random_bytes(32));
    }

    public function validateId($id): bool
    {
        return preg_match('/^[0-9a-f]{64}$/', $id) === 1 && $this->read($id) !== '';
    }

    public function updateTimestamp($id, $data): bool
    {
        return $this->write($id, $data);
    }
}

/**
 * Starts the request's session, or a new one with a cookie set on the
 * response.
 */
function startSession(): void
{
    ini_set('session.use_strict_mode', '1');
    session_set_save_handler(new Sessions(), true);
    session_name('sid');
    session_set_cookie_params(['path' => '/', 'httponly' => true, 'samesite' => 'Lax']);
    // The pages set their own Cache-Control, so PHP adds none.
    session_cache_limiter('');
    session_start();
}

/**
 * The visitor's IP address. Behind a load balancer or CDN, take it from the
 * header yours sets instead.
 *
 * @return string the address
 */
function ipOf(): string
{
    return $_SERVER['REMOTE_ADDR'];
}

/**
 * The session's answer, if it's still fresh and was given for this IP
 * address. Otherwise null, and the session counts as unchecked.
 *
 * @return null|array{answer: string, until: int, ip: string} the answer
 */
function checked(): ?array
{
    $human = $_SESSION['human'] ?? null;

    return is_array($human) && $human['until'] > time() && $human['ip'] === ipOf()
        ? $human
        : null;
}

/**
 * Sends an answer.
 *
 * @param int $status the status code
 * @param string $body the body
 * @param array<string, string> $headers more headers
 */
function send(int $status, string $body, array $headers = []): void
{
    http_response_code($status);
    foreach (array_merge(['Content-Type' => 'text/html; charset=utf-8'], $headers) as $name => $value) {
        header("{$name}: {$value}");
    }
    echo $body;
}

// Printed when the server starts, with links to follow up.
const FIND_OUT_MORE = "Find out more:\n" .
    "\tThe Pipeline API: https://github.com/51Degrees/51degrees-php/tree/main/pipeline\n" .
    "\tThis gate, explained: https://51degrees.com/documentation/_services__cloud__human_confidence.html\n" .
    "\tHuman Confidence quick start: https://51degrees.com/documentation/_human_confidence__quickstart.html\n" .
    "\tContact us: https://51degrees.com/contact-us";

/**
 * Answers the request PHP's built-in web server routed to this file.
 */
function serve(): void
{
    startSession();
    $method = $_SERVER['REQUEST_METHOD'];
    $path = (string) parse_url($_SERVER['REQUEST_URI'], PHP_URL_PATH);

    // The holding page posts the sealed value here.
    if ($method === 'POST' && $path === '/human-check') {
        $sealed = $_POST['humanconfidence'] ?? '';
        // Take the transaction value out of the session, so it's used once.
        $transaction = $_SESSION['transaction'] ?? '';
        unset($_SESSION['transaction']);
        $answer = redeem(is_string($sealed) ? $sealed : '', $transaction);
        if ($answer === 'Low') {
            error_log('Low: ' . ipOf() . ' ' . ($_SERVER['HTTP_USER_AGENT'] ?? ''));
        }
        $_SESSION['human'] = ['answer' => $answer, 'until' => time() + KEEP_SECONDS, 'ip' => ipOf()];
        sendToGa4($answer, $_POST['ga_client_id'] ?? null, $_POST['ga_session_id'] ?? null);
        send(204, '');

        return;
    }

    // Pages for people. Unchecked sessions get the holding page first.
    if ($method === 'GET' && preg_match('~^/products/[^/]+$~', $path) === 1) {
        $human = checked();
        if ($human === null) {
            // A random value ties the sealed value the page gets to this session.
            $_SESSION['transaction'] = $_SESSION['transaction'] ?? bin2hex(random_bytes(32));
            send(200, holdingPage($_SESSION['transaction']), ['Cache-Control' => 'no-store']);

            return;
        }
        if ($human['answer'] === 'High') {
            send(200, 'Product page with prices');

            return;
        }
        send(302, '', [
            'Location' => $human['answer'] === 'Low' ? '/automated-access' : '/challenge'
        ]);

        return;
    }

    // APIs answer only sessions the gate has let in.
    if ($method === 'GET' && preg_match('~^/api/prices/[^/]+$~', $path) === 1) {
        if ((checked()['answer'] ?? null) !== 'High') {
            send(403, '');

            return;
        }
        send(200, (string) json_encode(['price' => 19.99]), ['Content-Type' => 'application/json']);

        return;
    }
    if ($method === 'GET' && $path === '/challenge') {
        send(200, 'Your CAPTCHA, sign-in, or notice goes here.');

        return;
    }
    if ($method === 'GET' && $path === '/automated-access') {
        send(200, 'This page is for people. To use our prices in ' .
            'software, ask us about a data license.');

        return;
    }
    send(404, 'Not found');
}

if (PHP_SAPI === 'cli') {
    // Run with php, start PHP's built-in web server with this file as the
    // router.
    echo 'Open http://localhost:' . PORT . "/products/1\n" . FIND_OUT_MORE . "\n";
    exit(proc_close(proc_open([PHP_BINARY, '-S', 'localhost:' . PORT, __FILE__], [], $pipes)));
}
serve();
```
@endsnippet
@startsnippet{node}
This needs Node.js 22 or later and no packages. Save it as `server.js`, then run it with your keys.

```bash
_51DEGREES_RESOURCE_KEY=YOUR_RESOURCE_KEY _51DEGREES_LICENSE_KEY=YOUR_LICENSE_KEY node server.js
```

```js
// A Human Confidence gate in front of a retailer's product pages and price
// API, using only Node.js. Run it, then open
// http://localhost:5151/products/1
//
//   _51DEGREES_RESOURCE_KEY=... _51DEGREES_LICENSE_KEY=... node server.js
//
// Environment variables:
//   _51DEGREES_RESOURCE_KEY        goes in the holding page
//   _51DEGREES_LICENSE_KEY         stays on the server, and redeems
//   _51DEGREES_CLOUD_ENDPOINT      the API base, ending /api/v4/
//   _51DEGREES_EXAMPLE_HTTP_PORTS  the port, 5151 unless set
//   _51DEGREES_GA4_MEASUREMENT_ID  your GA4 measurement ID, G-..., to send
//                                  Human Confidence to Google Analytics
//   _51DEGREES_GA4_API_SECRET      a Measurement Protocol API secret for
//                                  that stream, which stays on the server
//   _51DEGREES_GA4_ENDPOINT        GA4's collect address, unless set
const { randomBytes } = require('crypto');
const { createServer } = require('http');

const CLOUD = (process.env._51DEGREES_CLOUD_ENDPOINT ||
  'https://cloud.51degrees.com/api/v4/').replace(/\/*$/, '/');
const LICENSE = process.env._51DEGREES_LICENSE_KEY; // stays on the server
const RESOURCE = process.env._51DEGREES_RESOURCE_KEY || ''; // goes in the page
const PORT = Number(
  (process.env._51DEGREES_EXAMPLE_HTTP_PORTS || '5151').split(',')[0]);
const KEEP_MS = 30 * 60 * 1000; // check again after 30 minutes
const TIMEOUT_MS = 2000; // a slow cloud can't hold up the website longer
const MAX_SEALED = 16384; // larger than any sealed value, never sent
const GA4_ID = process.env._51DEGREES_GA4_MEASUREMENT_ID || '';
const GA4_SECRET = process.env._51DEGREES_GA4_API_SECRET || ''; // server only
// Google's validation server, /debug/mp/collect, answers with what is wrong
// with an event and collects nothing.
const GA4_ENDPOINT = process.env._51DEGREES_GA4_ENDPOINT ||
  'https://www.google-analytics.com/mp/collect';

/**
 * Redeems a sealed value with the cloud, for the session's transaction.
 *
 * @param {string} sealed the sealed value the page sent
 * @param {string|undefined} transaction the session's transaction value
 * @returns {Promise<string>} High, Medium or Low. Medium when the cloud
 * can't be reached or doesn't answer in 2 seconds
 */
async function redeem (sealed, transaction) {
  // An empty or oversized value is never sent, and counts as Medium. So is
  // a value from a session with no transaction, which can't be tied to it.
  if (!sealed || Buffer.byteLength(sealed) > MAX_SEALED || !transaction) {
    return 'Medium';
  }
  let response;
  try {
    response = await fetch(CLOUD + 'hc/redeem', {
      method: 'POST',
      // The License Key goes in a header, never the URL or the page.
      headers: { 'X-51D-License-Key': LICENSE },
      // The cloud redeems the value only for the transaction it was made for.
      body: new URLSearchParams({ sealedResult: sealed, transaction }),
      signal: AbortSignal.timeout(TIMEOUT_MS)
    });
  } catch {
    // The cloud couldn't be reached in time, so the value is Medium.
    return 'Medium';
  }
  // An error status counts as Medium.
  if (!response.ok) return 'Medium';
  try {
    const json = await response.json();
    // Any status other than success counts as Medium.
    return json.status === 'success' &&
      ['High', 'Medium', 'Low'].includes(json.humanConfidence)
      ? json.humanConfidence
      : 'Medium';
  } catch {
    // An answer that isn't JSON counts as Medium.
    return 'Medium';
  }
}

/**
 * Sends the level to GA4 as the page's own event, fod, through the
 * Measurement Protocol, so it joins the visitor's visit. It sends only when
 * both GA4 settings are set and the page sent its GA4 client ID.
 *
 * @param {string} answer High, Medium or Low
 * @param {string|null} clientId the page's GA4 client ID
 * @param {string|null} sessionId the page's GA4 session ID
 */
async function sendToGa4 (answer, clientId, sessionId) {
  if (!GA4_ID || !GA4_SECRET || !/^[\w.-]{1,100}$/.test(clientId || '')) {
    return;
  }
  const params = { derived_humanconfidence: answer };
  // The session ID joins the event to the visit the page's tag started.
  if (/^\d{1,15}$/.test(sessionId || '')) params.session_id = Number(sessionId);
  try {
    const response = await fetch(GA4_ENDPOINT +
      '?measurement_id=' + encodeURIComponent(GA4_ID) +
      '&api_secret=' + encodeURIComponent(GA4_SECRET), {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({
        client_id: clientId,
        events: [{ name: 'fod', params }]
      }),
      signal: AbortSignal.timeout(TIMEOUT_MS)
    });
    // GA4 answers with no body. Its validation server answers with what is
    // wrong with the event, if anything.
    const text = await response.text();
    if (!response.ok || text) console.log('GA4:', response.status, text);
  } catch (error) {
    console.error('GA4:', error.message);
  }
}

/**
 * The page an unchecked session gets. It loads the 51Degrees script with
 * the Resource Key and the session's transaction value, posts the sealed
 * value to /human-check, with the page's GA4 client ID and session ID when
 * GA4 is set up, and reloads.
 *
 * @param {string} transaction the session's transaction value
 * @returns {string} the page
 */
function holdingPage (transaction) {
  // Your Google tag, with no page view for this holding page.
  const tag = GA4_ID
    ? `<script async src="https://www.googletagmanager.com/gtag/js?id=${encodeURIComponent(GA4_ID)}"></script>
<script>
window.dataLayer = window.dataLayer || [];
function gtag() { dataLayer.push(arguments); }
gtag('js', new Date());
gtag('config', ${JSON.stringify(GA4_ID)}, { send_page_view: false });
</script>
`
    : '';
  return `<!doctype html>
<html lang="en"><head><meta charset="utf-8"><title>One moment</title></head>
<body><p>One moment, please.</p>
${tag}<script src="${CLOUD}${encodeURIComponent(RESOURCE)}.js?transaction=${encodeURIComponent(transaction)}"></script>
<script>
var GA4 = ${JSON.stringify(GA4_ID)};
var sent = false;
function send(value) {
  if (sent) return;
  sent = true;
  var body = 'humanconfidence=' + encodeURIComponent(value || '');
  var posted = false;
  function post() {
    if (posted) return;
    posted = true;
    fetch('/human-check', {
      method: 'POST',
      headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
      body: body
    }).finally(function () { location.reload(); });
  }
  if (!GA4 || typeof gtag === 'undefined') return post();
  // The GA4 client ID and session ID go with the sealed value, so the
  // server's event joins this visit. A blocked tag never answers, so the
  // page posts without them after a second.
  var asked = 0;
  function got(name) {
    return function (id) {
      if (id) body += '&' + name + '=' + encodeURIComponent(id);
      if (++asked === 2) post();
    };
  }
  gtag('get', GA4, 'client_id', got('ga_client_id'));
  gtag('get', GA4, 'session_id', got('ga_session_id'));
  setTimeout(post, 1000);
}
// If the script hasn't completed after 10 seconds, carry on without it.
setTimeout(function () { send(''); }, 10000);
if (typeof fod !== 'undefined') {
  fod.complete(function (data) {
    send(data.derived && data.derived.humanconfidence);
  });
}
</script></body></html>`;
}

// Each session is kept on the server, under a random id in its cookie.
const sessions = new Map();

/**
 * The request's session, or a new one with a cookie set on the response.
 *
 * @param {import('http').IncomingMessage} req the request
 * @param {import('http').ServerResponse} res the response
 * @returns {object} the session
 */
function sessionOf (req, res) {
  const id = /(?:^|;\s*)sid=([0-9a-f]{64})/.exec(req.headers.cookie || '');
  if (id && sessions.has(id[1])) return sessions.get(id[1]);
  const fresh = randomBytes(32).toString('hex');
  const session = {};
  sessions.set(fresh, session);
  res.setHeader('Set-Cookie',
    `sid=${fresh}; Path=/; HttpOnly; SameSite=Lax`);
  return session;
}

/**
 * The visitor's IP address. Behind a load balancer or CDN, take it from the
 * header yours sets instead.
 *
 * @param {import('http').IncomingMessage} req the request
 * @returns {string} the address
 */
function ipOf (req) {
  return req.socket.remoteAddress;
}

/**
 * The session's answer, if it's still fresh and was given for this IP
 * address. Otherwise undefined, and the session counts as unchecked.
 *
 * @param {object} session the session
 * @param {import('http').IncomingMessage} req the request
 * @returns {object|undefined} the answer
 */
function checked (session, req) {
  const human = session.human;
  return human && human.until > Date.now() && human.ip === ipOf(req)
    ? human
    : undefined;
}

/**
 * Sends an answer.
 *
 * @param {import('http').ServerResponse} res the response
 * @param {number} status the status code
 * @param {string} body the body
 * @param {object} [headers] more headers
 */
function send (res, status, body, headers = {}) {
  res.writeHead(status, { 'Content-Type': 'text/html; charset=utf-8', ...headers });
  res.end(body);
}

/**
 * Reads a form body of up to 64 KB.
 *
 * @param {import('http').IncomingMessage} req the request
 * @returns {Promise<URLSearchParams>} the form
 */
function formOf (req) {
  return new Promise((resolve, reject) => {
    let body = '';
    req.on('data', (chunk) => {
      body += chunk;
      if (body.length > 65536) req.destroy();
    });
    req.on('end', () => resolve(new URLSearchParams(body)));
    req.on('error', reject);
  });
}

// Printed when the server starts, with links to follow up.
const FIND_OUT_MORE = [
  'Find out more:',
  '\tThe Pipeline API: https://github.com/51Degrees/51degrees-node/tree/main/pipeline',
  '\tThis gate, explained: https://51degrees.com/documentation/_services__cloud__human_confidence.html',
  '\tHuman Confidence quick start: https://51degrees.com/documentation/_human_confidence__quickstart.html',
  '\tContact us: https://51degrees.com/contact-us'
].join('\n');

const server = createServer(async (req, res) => {
  const session = sessionOf(req, res);
  const path = new URL(req.url, 'http://localhost').pathname;

  // The holding page posts the sealed value here.
  if (req.method === 'POST' && path === '/human-check') {
    const form = await formOf(req);
    const sealed = form.get('humanconfidence') || '';
    // Take the transaction value out of the session, so it's used once.
    const transaction = session.transaction;
    delete session.transaction;
    const answer = await redeem(sealed, transaction);
    if (answer === 'Low') {
      console.log('Low:', ipOf(req), req.headers['user-agent']);
    }
    session.human = { answer, until: Date.now() + KEEP_MS, ip: ipOf(req) };
    await sendToGa4(answer, form.get('ga_client_id'), form.get('ga_session_id'));
    return send(res, 204, '');
  }

  // Pages for people. Unchecked sessions get the holding page first.
  if (req.method === 'GET' && /^\/products\/[^/]+$/.test(path)) {
    const human = checked(session, req);
    if (!human) {
      // A random value ties the sealed value the page gets to this session.
      session.transaction ??= randomBytes(32).toString('hex');
      return send(res, 200, holdingPage(session.transaction),
        { 'Cache-Control': 'no-store' });
    }
    if (human.answer === 'High') {
      return send(res, 200, 'Product page with prices');
    }
    return send(res, 302, '', {
      Location: human.answer === 'Low' ? '/automated-access' : '/challenge'
    });
  }

  // APIs answer only sessions the gate has let in.
  if (req.method === 'GET' && /^\/api\/prices\/[^/]+$/.test(path)) {
    if (checked(session, req)?.answer !== 'High') return send(res, 403, '');
    return send(res, 200, JSON.stringify({ price: 19.99 }),
      { 'Content-Type': 'application/json' });
  }
  if (req.method === 'GET' && path === '/challenge') {
    return send(res, 200, 'Your CAPTCHA, sign-in, or notice goes here.');
  }
  if (req.method === 'GET' && path === '/automated-access') {
    return send(res, 200, 'This page is for people. To use our prices in ' +
      'software, ask us about a data license.');
  }
  send(res, 404, 'Not found');
});

server.listen(PORT, () => {
  console.log(`Open http://localhost:${PORT}/products/1`);
  console.log(FIND_OUT_MORE);
});
```
@endsnippet
@startsnippet{python}
This needs Python 3.10 or later and the `requests` package. Save it as `humanconfidence_gate.py`, then run these two commands.

```bash
pip install requests
_51DEGREES_RESOURCE_KEY=YOUR_RESOURCE_KEY _51DEGREES_LICENSE_KEY=YOUR_LICENSE_KEY python humanconfidence_gate.py
```

```python
# A Human Confidence gate in front of a retailer's product pages and price
# API, using only Python's standard library and requests. Run it, then open
# http://localhost:5151/products/1
#
#   _51DEGREES_RESOURCE_KEY=... _51DEGREES_LICENSE_KEY=... \
#     python humanconfidence_gate.py
#
# Environment variables:
#   _51DEGREES_RESOURCE_KEY        goes in the holding page
#   _51DEGREES_LICENSE_KEY         stays on the server, and redeems
#   _51DEGREES_CLOUD_ENDPOINT      the API base, ending /api/v4/
#   _51DEGREES_EXAMPLE_HTTP_PORTS  the port, 5151 unless set
#   _51DEGREES_GA4_MEASUREMENT_ID  your GA4 measurement ID, G-..., to send
#                                  Human Confidence to Google Analytics
#   _51DEGREES_GA4_API_SECRET      a Measurement Protocol API secret for
#                                  that stream, which stays on the server
#   _51DEGREES_GA4_ENDPOINT        GA4's collect address, unless set
import json
import os
import re
import secrets
import sys
import time
import urllib.parse
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

import requests

CLOUD = (os.environ.get("_51DEGREES_CLOUD_ENDPOINT") or
         "https://cloud.51degrees.com/api/v4/").rstrip("/") + "/"
LICENSE = os.environ.get("_51DEGREES_LICENSE_KEY", "")  # stays on the server
RESOURCE = os.environ.get("_51DEGREES_RESOURCE_KEY", "")  # goes in the page
PORT = int(
    (os.environ.get("_51DEGREES_EXAMPLE_HTTP_PORTS") or "5151").split(",")[0])
KEEP_SECONDS = 30 * 60  # check again after 30 minutes
TIMEOUT_SECONDS = 2  # a slow cloud can't hold up the website longer
MAX_SEALED = 16384  # larger than any sealed value, never sent
GA4_ID = os.environ.get("_51DEGREES_GA4_MEASUREMENT_ID", "")
GA4_SECRET = os.environ.get("_51DEGREES_GA4_API_SECRET", "")  # server only
# Google's validation server, /debug/mp/collect, answers with what is wrong
# with an event and collects nothing.
GA4_ENDPOINT = (os.environ.get("_51DEGREES_GA4_ENDPOINT") or
                "https://www.google-analytics.com/mp/collect")


def redeem(sealed, transaction):
    """
    Redeems a sealed value with the cloud, for the session's transaction.

    sealed is the sealed value the page sent, and transaction the session's
    transaction value or None. Returns High, Medium or Low. Medium when
    the cloud can't be reached or doesn't answer in 2 seconds.
    """
    # An empty or oversized value is never sent, and counts as Medium. So is
    # a value from a session with no transaction, which can't be tied to it.
    if not sealed or len(sealed.encode()) > MAX_SEALED or not transaction:
        return "Medium"
    try:
        response = requests.post(
            CLOUD + "hc/redeem",
            # The License Key goes in a header, never the URL or the page.
            headers={"X-51D-License-Key": LICENSE},
            # The cloud redeems the value only for the transaction it was
            # made for.
            data={"sealedResult": sealed, "transaction": transaction},
            timeout=TIMEOUT_SECONDS)
    except requests.RequestException:
        # The cloud couldn't be reached in time, so the value is Medium.
        return "Medium"
    # An error status counts as Medium.
    if not 200 <= response.status_code < 300:
        return "Medium"
    try:
        result = response.json()
    except ValueError:
        # An answer that isn't JSON counts as Medium.
        return "Medium"
    # Any status other than success counts as Medium.
    if (isinstance(result, dict) and result.get("status") == "success" and
            result.get("humanConfidence") in ("High", "Medium", "Low")):
        return result["humanConfidence"]
    return "Medium"


def send_to_ga4(answer, client_id, session_id):
    """
    Sends the level to GA4 as the page's own event, fod, through the
    Measurement Protocol, so it joins the visitor's visit. It sends only
    when both GA4 settings are set and the page sent its GA4 client ID.

    answer is High, Medium or Low, and client_id and session_id the page's
    GA4 client ID and session ID, or None.
    """
    if (not GA4_ID or not GA4_SECRET or
            not re.fullmatch(r"[A-Za-z0-9_.-]{1,100}", client_id or "")):
        return
    params = {"derived_humanconfidence": answer}
    # The session ID joins the event to the visit the page's tag started.
    if re.fullmatch(r"[0-9]{1,15}", session_id or ""):
        params["session_id"] = int(session_id)
    try:
        response = requests.post(
            GA4_ENDPOINT +
            "?measurement_id=" + urllib.parse.quote(GA4_ID, safe="") +
            "&api_secret=" + urllib.parse.quote(GA4_SECRET, safe=""),
            headers={"Content-Type": "application/json"},
            data=json.dumps({
                "client_id": client_id,
                "events": [{"name": "fod", "params": params}]
            }, separators=(",", ":")),
            timeout=TIMEOUT_SECONDS)
    except requests.RequestException as error:
        # The error's text holds the URL, and so the API secret, so only
        # its kind is logged.
        print("GA4:", type(error).__name__, file=sys.stderr, flush=True)
        return
    # GA4 answers with no body. Its validation server answers with what is
    # wrong with the event, if anything.
    if not 200 <= response.status_code < 300 or response.text:
        print("GA4:", response.status_code, response.text, flush=True)


def holding_page(transaction):
    """
    The page an unchecked session gets. It loads the 51Degrees script with
    the Resource Key and the session's transaction value, posts the sealed
    value to /human-check, with the page's GA4 client ID and session ID when
    GA4 is set up, and reloads.
    """
    # Your Google tag, with no page view for this holding page.
    tag = """<script async src="GTAG"></script>
<script>
window.dataLayer = window.dataLayer || [];
function gtag() { dataLayer.push(arguments); }
gtag('js', new Date());
gtag('config', GA4_ID, { send_page_view: false });
</script>
""".replace("GA4_ID", json.dumps(GA4_ID), 1).replace(
        "GTAG", "https://www.googletagmanager.com/gtag/js?id=" +
        urllib.parse.quote(GA4_ID, safe=""), 1) if GA4_ID else ""
    script = (CLOUD + urllib.parse.quote(RESOURCE, safe="") +
              ".js?transaction=" + urllib.parse.quote(transaction, safe=""))
    return """<!doctype html>
<html lang="en"><head><meta charset="utf-8"><title>One moment</title></head>
<body><p>One moment, please.</p>
""" + tag + """<script src="SCRIPT"></script>
<script>
var GA4 = GA4_ID;
var sent = false;
function send(value) {
  if (sent) return;
  sent = true;
  var body = 'humanconfidence=' + encodeURIComponent(value || '');
  var posted = false;
  function post() {
    if (posted) return;
    posted = true;
    fetch('/human-check', {
      method: 'POST',
      headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
      body: body
    }).finally(function () { location.reload(); });
  }
  if (!GA4 || typeof gtag === 'undefined') return post();
  // The GA4 client ID and session ID go with the sealed value, so the
  // server's event joins this visit. A blocked tag never answers, so the
  // page posts without them after a second.
  var asked = 0;
  function got(name) {
    return function (id) {
      if (id) body += '&' + name + '=' + encodeURIComponent(id);
      if (++asked === 2) post();
    };
  }
  gtag('get', GA4, 'client_id', got('ga_client_id'));
  gtag('get', GA4, 'session_id', got('ga_session_id'));
  setTimeout(post, 1000);
}
// If the script hasn't completed after 10 seconds, carry on without it.
setTimeout(function () { send(''); }, 10000);
if (typeof fod !== 'undefined') {
  fod.complete(function (data) {
    send(data.derived && data.derived.humanconfidence);
  });
}
</script></body></html>""".replace("GA4_ID", json.dumps(GA4_ID), 1).replace(
        "SCRIPT", script, 1)


# Each session is kept on the server, under a random id in its cookie.
sessions = {}


def session_of(handler):
    """
    The request's session, or a new one with a cookie set on the response.
    """
    found = re.search(r"(?:^|;\s*)sid=([0-9a-f]{64})",
                      handler.headers.get("Cookie", ""))
    if found and found.group(1) in sessions:
        return sessions[found.group(1)]
    fresh = secrets.token_hex(32)
    session = sessions[fresh] = {}
    handler.cookie = f"sid={fresh}; Path=/; HttpOnly; SameSite=Lax"
    return session


def ip_of(handler):
    """
    The visitor's IP address. Behind a load balancer or CDN, take it from
    the header yours sets instead.
    """
    return handler.client_address[0]


def checked(session, handler):
    """
    The session's answer, if it's still fresh and was given for this IP
    address. Otherwise None, and the session counts as unchecked.
    """
    human = session.get("human")
    if (human and human["until"] > time.time() and
            human["ip"] == ip_of(handler)):
        return human
    return None


def send(handler, status, body, headers=None):
    """Sends an answer."""
    data = body.encode()
    handler.send_response(status)
    headers = {"Content-Type": "text/html; charset=utf-8", **(headers or {})}
    if handler.cookie:
        headers["Set-Cookie"] = handler.cookie
    headers["Content-Length"] = str(len(data))
    for name, value in headers.items():
        handler.send_header(name, value)
    handler.end_headers()
    handler.wfile.write(data)


def form_of(handler):
    """Reads a form body of up to 64 KB, or None for a larger one."""
    try:
        length = int(handler.headers.get("Content-Length") or 0)
    except ValueError:
        return None
    if not 0 <= length <= 65536:
        return None
    body = handler.rfile.read(length).decode("utf-8", "replace")
    return urllib.parse.parse_qs(body)


# Printed when the server starts, with links to follow up.
FIND_OUT_MORE = "\n".join([
    "Find out more:",
    "\tPipeline API for Python: "
    "https://github.com/51Degrees/51degrees-python/tree/main/pipeline",
    "\tThis gate, explained: "
    "https://51degrees.com/documentation/_services__cloud__human_confidence.html",
    "\tHuman Confidence quick start: "
    "https://51degrees.com/documentation/_human_confidence__quickstart.html",
    "\tContact us: "
    "https://51degrees.com/contact-us",
])


class Gate(BaseHTTPRequestHandler):

    def do_GET(self):
        self.answer()

    def do_POST(self):
        self.answer()

    def log_message(self, format, *args):
        pass  # only the gate's own lines are printed

    def answer(self):
        self.cookie = None
        session = session_of(self)
        path = urllib.parse.urlsplit(self.path).path

        # The holding page posts the sealed value here.
        if self.command == "POST" and path == "/human-check":
            form = form_of(self)
            if form is None:
                return send(self, 413, "")
            sealed = form.get("humanconfidence", [""])[0]
            # Take the transaction value out of the session, so it's used
            # once.
            transaction = session.pop("transaction", None)
            answer = redeem(sealed, transaction)
            if answer == "Low":
                print("Low:", ip_of(self), self.headers.get("User-Agent"),
                      flush=True)
            session["human"] = {"answer": answer,
                                "until": time.time() + KEEP_SECONDS,
                                "ip": ip_of(self)}
            send_to_ga4(answer, form.get("ga_client_id", [None])[0],
                        form.get("ga_session_id", [None])[0])
            return send(self, 204, "")

        # Pages for people. Unchecked sessions get the holding page first.
        if self.command == "GET" and re.fullmatch(r"/products/[^/]+", path):
            human = checked(session, self)
            if not human:
                # A random value ties the sealed value the page gets to this
                # session.
                session.setdefault("transaction", secrets.token_hex(32))
                return send(self, 200, holding_page(session["transaction"]),
                            {"Cache-Control": "no-store"})
            if human["answer"] == "High":
                return send(self, 200, "Product page with prices")
            return send(self, 302, "", {
                "Location": "/automated-access" if human["answer"] == "Low"
                else "/challenge"})

        # APIs answer only sessions the gate has let in.
        if self.command == "GET" and re.fullmatch(r"/api/prices/[^/]+",
                                                  path):
            human = checked(session, self)
            if not human or human["answer"] != "High":
                return send(self, 403, "")
            return send(self, 200, '{"price": 19.99}',
                        {"Content-Type": "application/json"})
        if self.command == "GET" and path == "/challenge":
            return send(self, 200,
                        "Your CAPTCHA, sign-in, or notice goes here.")
        if self.command == "GET" and path == "/automated-access":
            return send(self, 200, "This page is for people. To use our "
                        "prices in software, ask us about a data license.")
        send(self, 404, "Not found")


def main():
    server = ThreadingHTTPServer(("", PORT), Gate)
    print(f"Open http://localhost:{PORT}/products/1", flush=True)
    print(FIND_OUT_MORE, flush=True)
    server.serve_forever()


if __name__ == "__main__":
    main()
```
@endsnippet
@startsnippet{go}
This needs Go and no modules. Save it as `main.go` in an empty folder, then run it there with your keys.

```bash
_51DEGREES_RESOURCE_KEY=YOUR_RESOURCE_KEY _51DEGREES_LICENSE_KEY=YOUR_LICENSE_KEY go run main.go
```

```go
// A Human Confidence gate in front of a retailer's product pages and price
// API, using only Go's standard library. Run it, then open
// http://localhost:5151/products/1
//
//	_51DEGREES_RESOURCE_KEY=... _51DEGREES_LICENSE_KEY=... go run main.go
//
// Environment variables:
//
//	_51DEGREES_RESOURCE_KEY        goes in the holding page
//	_51DEGREES_LICENSE_KEY         stays on the server, and redeems
//	_51DEGREES_CLOUD_ENDPOINT      the API base, ending /api/v4/
//	_51DEGREES_EXAMPLE_HTTP_PORTS  the port, 5151 unless set
//	_51DEGREES_GA4_MEASUREMENT_ID  your GA4 measurement ID, G-..., to send
//	                               Human Confidence to Google Analytics
//	_51DEGREES_GA4_API_SECRET      a Measurement Protocol API secret for
//	                               that stream, which stays on the server
//	_51DEGREES_GA4_ENDPOINT        GA4's collect address, unless set
package main

import (
	"crypto/rand"
	"encoding/hex"
	"encoding/json"
	"fmt"
	"html"
	"io"
	"log"
	"net"
	"net/http"
	"net/url"
	"os"
	"regexp"
	"strconv"
	"strings"
	"sync"
	"time"
)

var (
	endpoint = strings.TrimRight(env("_51DEGREES_CLOUD_ENDPOINT",
		"https://cloud.51degrees.com/api/v4/"), "/") + "/"
	licenseKey  = os.Getenv("_51DEGREES_LICENSE_KEY")  // stays on the server
	resourceKey = os.Getenv("_51DEGREES_RESOURCE_KEY") // goes in the page
	port        = strings.TrimSpace(strings.Split(
		env("_51DEGREES_EXAMPLE_HTTP_PORTS", "5151"), ",")[0])
)

const (
	keepFor   = 30 * time.Minute // check again after 30 minutes
	timeout   = 2 * time.Second  // a slow cloud can't hold up the website longer
	maxSealed = 16384            // larger than any sealed value, never sent
)

var (
	ga4ID     = os.Getenv("_51DEGREES_GA4_MEASUREMENT_ID")
	ga4Secret = os.Getenv("_51DEGREES_GA4_API_SECRET") // server only
	// Google's validation server, /debug/mp/collect, answers with what is
	// wrong with an event and collects nothing.
	ga4Endpoint = env("_51DEGREES_GA4_ENDPOINT",
		"https://www.google-analytics.com/mp/collect")
)

// client calls the cloud. Its limit covers the whole call, answer included.
var client = &http.Client{Timeout: timeout}

// redeem redeems a sealed value with the cloud, for the session's
// transaction. It returns High, Medium or Low. Medium when the cloud can't
// be reached or doesn't answer in 2 seconds.
func redeem(sealed, transaction string) string {
	// An empty or oversized value is never sent, and counts as Medium. So is
	// a value from a session with no transaction, which can't be tied to it.
	if sealed == "" || len(sealed) > maxSealed || transaction == "" {
		return "Medium"
	}
	// The cloud redeems the value only for the transaction it was made for.
	body := url.Values{"sealedResult": {sealed}, "transaction": {transaction}}
	request, err := http.NewRequest(http.MethodPost, endpoint+"hc/redeem",
		strings.NewReader(body.Encode()))
	if err != nil {
		return "Medium"
	}
	request.Header.Set("Content-Type", "application/x-www-form-urlencoded")
	// The License Key goes in a header, never the URL or the page.
	request.Header.Set("X-51D-License-Key", licenseKey)
	response, err := client.Do(request)
	if err != nil {
		// The cloud couldn't be reached in time, so the value is Medium.
		return "Medium"
	}
	defer response.Body.Close()
	text, err := io.ReadAll(response.Body)
	if err != nil {
		// The answer didn't arrive in time, so the value is Medium.
		return "Medium"
	}
	// An error status counts as Medium.
	if response.StatusCode < 200 || response.StatusCode > 299 {
		return "Medium"
	}
	var answer struct {
		Status          string `json:"status"`
		HumanConfidence string `json:"humanConfidence"`
	}
	if json.Unmarshal(text, &answer) != nil {
		// An answer that isn't JSON counts as Medium.
		return "Medium"
	}
	// Any status other than success counts as Medium.
	switch {
	case answer.Status != "success":
		return "Medium"
	case answer.HumanConfidence == "High", answer.HumanConfidence == "Medium",
		answer.HumanConfidence == "Low":
		return answer.HumanConfidence
	}
	return "Medium"
}

var (
	ga4ClientID  = regexp.MustCompile(`^[A-Za-z0-9_.-]{1,100}$`)
	ga4SessionID = regexp.MustCompile(`^[0-9]{1,15}$`)
)

// sendToGa4 sends the level to GA4 as the page's own event, fod, through the
// Measurement Protocol, so it joins the visitor's visit. It sends only when
// both GA4 settings are set and the page sent its GA4 client ID. answer is
// High, Medium or Low, and clientID and sessionID the page's GA4 client ID
// and session ID.
func sendToGa4(answer, clientID, sessionID string) {
	if ga4ID == "" || ga4Secret == "" || !ga4ClientID.MatchString(clientID) {
		return
	}
	params := map[string]any{"derived_humanconfidence": answer}
	// The session ID joins the event to the visit the page's tag started.
	if ga4SessionID.MatchString(sessionID) {
		params["session_id"], _ = strconv.ParseInt(sessionID, 10, 64)
	}
	body, _ := json.Marshal(struct {
		ClientID string `json:"client_id"`
		Events   []any  `json:"events"`
	}{clientID, []any{map[string]any{"name": "fod", "params": params}}})
	request, err := http.NewRequest(http.MethodPost, ga4Endpoint+
		"?measurement_id="+url.QueryEscape(ga4ID)+
		"&api_secret="+url.QueryEscape(ga4Secret), strings.NewReader(string(body)))
	if err != nil {
		fmt.Fprintln(os.Stderr, "GA4: the endpoint is not a URL")
		return
	}
	request.Header.Set("Content-Type", "application/json")
	response, err := client.Do(request)
	var text []byte
	if err == nil {
		defer response.Body.Close()
		text, err = io.ReadAll(response.Body)
	}
	if err != nil {
		// The error's text holds the URL, and so the API secret, so only its
		// kind is logged.
		kind := "request failed"
		if e, ok := err.(net.Error); ok && e.Timeout() {
			kind = "timeout"
		}
		fmt.Fprintln(os.Stderr, "GA4:", kind)
		return
	}
	// GA4 answers with no body. Its validation server answers with what is
	// wrong with the event, if anything.
	if response.StatusCode < 200 || response.StatusCode > 299 || len(text) > 0 {
		fmt.Println("GA4:", response.StatusCode, string(text))
	}
}

// holdingPage is the page an unchecked session gets. It loads the 51Degrees
// script with the Resource Key and the session's transaction value, posts
// the sealed value to /human-check, with the page's GA4 client ID and
// session ID when GA4 is set up, and reloads.
func holdingPage(transaction string) string {
	script := endpoint + url.PathEscape(resourceKey) + ".js?transaction=" +
		url.QueryEscape(transaction)
	id, _ := json.Marshal(ga4ID)
	// Your Google tag, with no page view for this holding page.
	tag := ""
	if ga4ID != "" {
		tag = `<script async src="` + html.EscapeString(
			"https://www.googletagmanager.com/gtag/js?id="+url.QueryEscape(ga4ID)) + `"></script>
<script>
window.dataLayer = window.dataLayer || [];
function gtag() { dataLayer.push(arguments); }
gtag('js', new Date());
gtag('config', ` + string(id) + `, { send_page_view: false });
</script>
`
	}
	return `<!doctype html>
<html lang="en"><head><meta charset="utf-8"><title>One moment</title></head>
<body><p>One moment, please.</p>
` + tag + `<script src="` + html.EscapeString(script) + `"></script>
<script>
var GA4 = ` + string(id) + `;
var sent = false;
function send(value) {
  if (sent) return;
  sent = true;
  var body = 'humanconfidence=' + encodeURIComponent(value || '');
  var posted = false;
  function post() {
    if (posted) return;
    posted = true;
    fetch('/human-check', {
      method: 'POST',
      headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
      body: body
    }).finally(function () { location.reload(); });
  }
  if (!GA4 || typeof gtag === 'undefined') return post();
  // The GA4 client ID and session ID go with the sealed value, so the
  // server's event joins this visit. A blocked tag never answers, so the
  // page posts without them after a second.
  var asked = 0;
  function got(name) {
    return function (id) {
      if (id) body += '&' + name + '=' + encodeURIComponent(id);
      if (++asked === 2) post();
    };
  }
  gtag('get', GA4, 'client_id', got('ga_client_id'));
  gtag('get', GA4, 'session_id', got('ga_session_id'));
  setTimeout(post, 1000);
}
// If the script hasn't completed after 10 seconds, carry on without it.
setTimeout(function () { send(''); }, 10000);
if (typeof fod !== 'undefined') {
  fod.complete(function (data) {
    send(data.derived && data.derived.humanconfidence);
  });
}
</script></body></html>`
}

// session is what the server keeps for each session.
type session struct {
	transaction string // the transaction value, until it's used
	human       *human // the answer, once the session has been checked
}

// human is an answer, kept until a time, for the IP address it was given
// for.
type human struct {
	answer string
	until  time.Time
	ip     string
}

// Each session is kept on the server, under a random id in its cookie. mu
// guards the sessions and what they hold.
var (
	mu       sync.Mutex
	sessions = map[string]*session{}
)

// randomHex returns 32 random bytes as hex.
func randomHex() string {
	b := make([]byte, 32)
	if _, err := rand.Read(b); err != nil {
		panic(err)
	}
	return hex.EncodeToString(b)
}

// sessionOf returns the request's session, or a new one with a cookie set on
// the response.
func sessionOf(w http.ResponseWriter, r *http.Request) *session {
	mu.Lock()
	defer mu.Unlock()
	if cookie, err := r.Cookie("sid"); err == nil && sessions[cookie.Value] != nil {
		return sessions[cookie.Value]
	}
	fresh := randomHex()
	s := &session{}
	sessions[fresh] = s
	http.SetCookie(w, &http.Cookie{Name: "sid", Value: fresh, Path: "/",
		HttpOnly: true, SameSite: http.SameSiteLaxMode})
	return s
}

// ipOf returns the visitor's IP address. Behind a load balancer or CDN, take
// it from the header yours sets instead.
func ipOf(r *http.Request) string {
	ip, _, _ := net.SplitHostPort(r.RemoteAddr)
	return ip
}

// checked returns the session's answer, if it's still fresh and was given
// for this IP address. Otherwise nil, and the session counts as unchecked.
func checked(s *session, r *http.Request) *human {
	mu.Lock()
	defer mu.Unlock()
	h := s.human
	if h != nil && time.Now().Before(h.until) && h.ip == ipOf(r) {
		return h
	}
	return nil
}

// send sends an answer, with more headers as name and value pairs.
func send(w http.ResponseWriter, status int, body string, headers ...string) {
	w.Header().Set("Content-Type", "text/html; charset=utf-8")
	for i := 0; i+1 < len(headers); i += 2 {
		w.Header().Set(headers[i], headers[i+1])
	}
	w.WriteHeader(status)
	io.WriteString(w, body)
}

// env returns an environment variable, or a default when it's not set.
func env(name, fallback string) string {
	if value := os.Getenv(name); value != "" {
		return value
	}
	return fallback
}

// Printed when the server starts, with links to follow up.
const findOutMore = `Find out more:
	The Pipeline API: https://github.com/51Degrees/51degrees-go/tree/main/pipeline
	This gate, explained: https://51degrees.com/documentation/_services__cloud__human_confidence.html
	Human Confidence quick start: https://51degrees.com/documentation/_human_confidence__quickstart.html
	Contact us: https://51degrees.com/contact-us`

var (
	productPath = regexp.MustCompile(`^/products/[^/]+$`)
	pricePath   = regexp.MustCompile(`^/api/prices/[^/]+$`)
)

// handle answers one request.
func handle(w http.ResponseWriter, r *http.Request) {
	s := sessionOf(w, r)
	path := r.URL.Path

	// The holding page posts the sealed value here.
	if r.Method == http.MethodPost && path == "/human-check" {
		r.Body = http.MaxBytesReader(w, r.Body, 65536)
		sealed := r.PostFormValue("humanconfidence")
		// Take the transaction value out of the session, so it's used once.
		mu.Lock()
		transaction := s.transaction
		s.transaction = ""
		mu.Unlock()
		answer := redeem(sealed, transaction)
		if answer == "Low" {
			fmt.Println("Low:", ipOf(r), r.UserAgent())
		}
		mu.Lock()
		s.human = &human{answer, time.Now().Add(keepFor), ipOf(r)}
		mu.Unlock()
		sendToGa4(answer, r.PostFormValue("ga_client_id"),
			r.PostFormValue("ga_session_id"))
		send(w, http.StatusNoContent, "")
		return
	}

	// Pages for people. Unchecked sessions get the holding page first.
	if r.Method == http.MethodGet && productPath.MatchString(path) {
		h := checked(s, r)
		if h == nil {
			// A random value ties the sealed value the page gets to this
			// session.
			mu.Lock()
			if s.transaction == "" {
				s.transaction = randomHex()
			}
			transaction := s.transaction
			mu.Unlock()
			send(w, http.StatusOK, holdingPage(transaction),
				"Cache-Control", "no-store")
			return
		}
		if h.answer == "High" {
			send(w, http.StatusOK, "Product page with prices")
			return
		}
		location := "/challenge"
		if h.answer == "Low" {
			location = "/automated-access"
		}
		send(w, http.StatusFound, "", "Location", location)
		return
	}

	// APIs answer only sessions the gate has let in.
	if r.Method == http.MethodGet && pricePath.MatchString(path) {
		if h := checked(s, r); h == nil || h.answer != "High" {
			send(w, http.StatusForbidden, "")
			return
		}
		send(w, http.StatusOK, `{"price":19.99}`, "Content-Type", "application/json")
		return
	}
	if r.Method == http.MethodGet && path == "/challenge" {
		send(w, http.StatusOK, "Your CAPTCHA, sign-in, or notice goes here.")
		return
	}
	if r.Method == http.MethodGet && path == "/automated-access" {
		send(w, http.StatusOK, "This page is for people. To use our prices in "+
			"software, ask us about a data license.")
		return
	}
	send(w, http.StatusNotFound, "Not found")
}

func main() {
	listener, err := net.Listen("tcp", "localhost:"+port)
	if err != nil {
		log.Fatal(err)
	}
	fmt.Println("Open http://localhost:" + port + "/products/1")
	fmt.Println(findOutMore)
	server := &http.Server{
		Handler: http.HandlerFunc(handle),
		// A limit on reading the request headers, so a slow client can't
		// hold a connection open.
		ReadHeaderTimeout: 10 * time.Second,
	}
	log.Fatal(server.Serve(listener))
}
```
@endsnippet
@startsnippet{rust}
This needs Rust and five crates. Make a project, add the crates, put this in its `src/main.rs`, then run it with your keys.

```bash
cargo new human-confidence-gate
cd human-confidence-gate
cargo add axum@0.8 serde_json@1 getrandom@0.3
cargo add tokio@1 --features rt-multi-thread,macros,net
cargo add reqwest@0.13 --no-default-features --features rustls,form,json
_51DEGREES_RESOURCE_KEY=YOUR_RESOURCE_KEY _51DEGREES_LICENSE_KEY=YOUR_LICENSE_KEY cargo run
```

```rust
// A Human Confidence gate in front of a retailer's product pages and price
// API, using axum, tokio and reqwest. Run it, then open
// http://localhost:5151/products/1
//
//   _51DEGREES_RESOURCE_KEY=... _51DEGREES_LICENSE_KEY=... cargo run
//
// Environment variables:
//   _51DEGREES_RESOURCE_KEY        goes in the holding page
//   _51DEGREES_LICENSE_KEY         stays on the server, and redeems
//   _51DEGREES_CLOUD_ENDPOINT      the API base, ending /api/v4/
//   _51DEGREES_EXAMPLE_HTTP_PORTS  the port, 5151 unless set
//   _51DEGREES_GA4_MEASUREMENT_ID  your GA4 measurement ID, G-..., to send
//                                  Human Confidence to Google Analytics
//   _51DEGREES_GA4_API_SECRET      a Measurement Protocol API secret for
//                                  that stream, which stays on the server
//   _51DEGREES_GA4_ENDPOINT        GA4's collect address, unless set
use std::collections::HashMap;
use std::env;
use std::net::{IpAddr, SocketAddr};
use std::sync::{LazyLock, Mutex};
use std::time::{Duration, Instant};

use axum::extract::{ConnectInfo, DefaultBodyLimit, Form, FromRequest, Request};
use axum::http::header::{CACHE_CONTROL, CONTENT_TYPE, LOCATION, SET_COOKIE};
use axum::http::{HeaderMap, HeaderName, HeaderValue, Method, StatusCode};
use axum::response::{IntoResponse, Response};
use axum::Router;

/// An environment variable, or the default when it's unset or empty.
fn setting(name: &str, default: &str) -> String {
    env::var(name)
        .ok()
        .filter(|value| !value.is_empty())
        .unwrap_or_else(|| default.to_owned())
}

static CLOUD: LazyLock<String> = LazyLock::new(|| {
    let base = setting(
        "_51DEGREES_CLOUD_ENDPOINT",
        "https://cloud.51degrees.com/api/v4/",
    );
    format!("{}/", base.trim_end_matches('/'))
});
// Stays on the server.
static LICENSE: LazyLock<String> = LazyLock::new(|| setting("_51DEGREES_LICENSE_KEY", ""));
// Goes in the page.
static RESOURCE: LazyLock<String> = LazyLock::new(|| setting("_51DEGREES_RESOURCE_KEY", ""));
static PORT: LazyLock<u16> = LazyLock::new(|| {
    let ports = setting("_51DEGREES_EXAMPLE_HTTP_PORTS", "5151");
    ports
        .split(',')
        .next()
        .unwrap_or("")
        .trim()
        .parse()
        .unwrap_or(5151)
});
// Check again after 30 minutes.
const KEEP: Duration = Duration::from_secs(30 * 60);
// A slow cloud can't hold up the website longer.
const TIMEOUT: Duration = Duration::from_secs(2);
// Larger than any sealed value, never sent.
const MAX_SEALED: usize = 16384;
static GA4_ID: LazyLock<String> = LazyLock::new(|| setting("_51DEGREES_GA4_MEASUREMENT_ID", ""));
// Server only.
static GA4_SECRET: LazyLock<String> = LazyLock::new(|| setting("_51DEGREES_GA4_API_SECRET", ""));
// Google's validation server, /debug/mp/collect, answers with what is wrong
// with an event and collects nothing.
static GA4_ENDPOINT: LazyLock<String> = LazyLock::new(|| {
    setting(
        "_51DEGREES_GA4_ENDPOINT",
        "https://www.google-analytics.com/mp/collect",
    )
});

// One client for every call to the cloud, each limited to 2 seconds in all.
static CLIENT: LazyLock<reqwest::Client> = LazyLock::new(|| {
    reqwest::Client::builder()
        .timeout(TIMEOUT)
        .build()
        .expect("the HTTP client starts")
});

/// Redeems a sealed value with the cloud, for the session's transaction.
/// Returns High, Medium or Low. Medium when the cloud can't be reached or
/// doesn't answer in 2 seconds.
async fn redeem(sealed: &str, transaction: Option<String>) -> &'static str {
    // An empty or oversized value is never sent, and counts as Medium. So is
    // a value from a session with no transaction, which can't be tied to it.
    let Some(transaction) = transaction else {
        return "Medium";
    };
    if sealed.is_empty() || sealed.len() > MAX_SEALED {
        return "Medium";
    }
    let sent = CLIENT
        .post(format!("{}hc/redeem", *CLOUD))
        // The License Key goes in a header, never the URL or the page.
        .header("X-51D-License-Key", LICENSE.as_str())
        // The cloud redeems the value only for the transaction it was made for.
        .form(&[("sealedResult", sealed), ("transaction", &transaction)])
        .send()
        .await;
    let Ok(response) = sent else {
        // The cloud couldn't be reached in time, so the value is Medium.
        return "Medium";
    };
    // An error status counts as Medium.
    if !response.status().is_success() {
        return "Medium";
    }
    let Ok(json) = response.json::<serde_json::Value>().await else {
        // An answer that isn't JSON counts as Medium.
        return "Medium";
    };
    // Any status other than success counts as Medium.
    if json["status"] != "success" {
        return "Medium";
    }
    match json["humanConfidence"].as_str() {
        Some("High") => "High",
        Some("Low") => "Low",
        _ => "Medium",
    }
}

/// Percent-encodes a value, as JavaScript's encodeURIComponent does.
fn encode(value: &str) -> String {
    value
        .bytes()
        .map(|byte| match byte {
            b'A'..=b'Z' | b'a'..=b'z' | b'0'..=b'9' => (byte as char).to_string(),
            b'-' | b'_' | b'.' | b'!' | b'~' | b'*' | b'\'' | b'(' | b')' => {
                (byte as char).to_string()
            }
            _ => format!("%{byte:02X}"),
        })
        .collect()
}

/// Sends the level to GA4 as the page's own event, fod, through the
/// Measurement Protocol, so it joins the visitor's visit. It sends only when
/// both GA4 settings are set and the page sent its GA4 client ID. The answer
/// is High, Medium or Low, and the client ID and session ID are the page's.
async fn send_to_ga4(answer: &str, client_id: Option<&str>, session_id: Option<&str>) {
    let client_id = client_id.unwrap_or_default();
    let client_id_ok = (1..=100).contains(&client_id.len())
        && client_id
            .bytes()
            .all(|b| b.is_ascii_alphanumeric() || matches!(b, b'_' | b'.' | b'-'));
    if GA4_ID.is_empty() || GA4_SECRET.is_empty() || !client_id_ok {
        return;
    }
    let mut params = serde_json::json!({ "derived_humanconfidence": answer });
    // The session ID joins the event to the visit the page's tag started.
    let session_id = session_id.unwrap_or_default();
    if (1..=15).contains(&session_id.len()) && session_id.bytes().all(|b| b.is_ascii_digit()) {
        params["session_id"] = session_id.parse::<u64>().unwrap_or_default().into();
    }
    let sent = CLIENT
        .post(format!(
            "{}?measurement_id={}&api_secret={}",
            *GA4_ENDPOINT,
            encode(&GA4_ID),
            encode(&GA4_SECRET)
        ))
        .json(&serde_json::json!({
            "client_id": client_id,
            "events": [{ "name": "fod", "params": params }]
        }))
        .send()
        .await;
    let answered = match sent {
        Ok(response) => {
            let status = response.status();
            response.text().await.map(|text| (status, text))
        }
        Err(error) => Err(error),
    };
    match answered {
        // GA4 answers with no body. Its validation server answers with what
        // is wrong with the event, if anything.
        Ok((status, text)) => {
            if !status.is_success() || !text.is_empty() {
                println!("GA4: {} {text}", status.as_u16());
            }
        }
        // The error's text holds the URL, and so the API secret, so only its
        // kind is logged.
        Err(error) if error.is_timeout() => eprintln!("GA4: timeout"),
        Err(_) => eprintln!("GA4: request failed"),
    }
}

/// The page an unchecked session gets. It loads the 51Degrees script with
/// the Resource Key and the session's transaction value, posts the sealed
/// value to /human-check, with the page's GA4 client ID and session ID when
/// GA4 is set up, and reloads.
fn holding_page(transaction: &str) -> String {
    let script = format!(
        "{}{}.js?transaction={}",
        *CLOUD,
        encode(&RESOURCE),
        encode(transaction)
    );
    let id = serde_json::Value::from(GA4_ID.as_str()).to_string();
    // Your Google tag, with no page view for this holding page.
    let tag = if GA4_ID.is_empty() {
        String::new()
    } else {
        format!(
            r#"<script async src="https://www.googletagmanager.com/gtag/js?id={}"></script>
<script>
window.dataLayer = window.dataLayer || [];
function gtag() {{ dataLayer.push(arguments); }}
gtag('js', new Date());
gtag('config', {id}, {{ send_page_view: false }});
</script>
"#,
            encode(&GA4_ID)
        )
    };
    r#"<!doctype html>
<html lang="en"><head><meta charset="utf-8"><title>One moment</title></head>
<body><p>One moment, please.</p>
GOOGLE_TAG<script src="SCRIPT"></script>
<script>
var GA4 = GA4_JSON;
var sent = false;
function send(value) {
  if (sent) return;
  sent = true;
  var body = 'humanconfidence=' + encodeURIComponent(value || '');
  var posted = false;
  function post() {
    if (posted) return;
    posted = true;
    fetch('/human-check', {
      method: 'POST',
      headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
      body: body
    }).finally(function () { location.reload(); });
  }
  if (!GA4 || typeof gtag === 'undefined') return post();
  // The GA4 client ID and session ID go with the sealed value, so the
  // server's event joins this visit. A blocked tag never answers, so the
  // page posts without them after a second.
  var asked = 0;
  function got(name) {
    return function (id) {
      if (id) body += '&' + name + '=' + encodeURIComponent(id);
      if (++asked === 2) post();
    };
  }
  gtag('get', GA4, 'client_id', got('ga_client_id'));
  gtag('get', GA4, 'session_id', got('ga_session_id'));
  setTimeout(post, 1000);
}
// If the script hasn't completed after 10 seconds, carry on without it.
setTimeout(function () { send(''); }, 10000);
if (typeof fod !== 'undefined') {
  fod.complete(function (data) {
    send(data.derived && data.derived.humanconfidence);
  });
}
</script></body></html>"#
        .replace("SCRIPT", &script)
        .replace("GA4_JSON", &id)
        // Last, so nothing in the tag is replaced.
        .replace("GOOGLE_TAG", &tag)
}

/// The answer a session was given, until when, and for which IP address.
#[derive(Clone)]
struct Human {
    answer: &'static str,
    until: Instant,
    ip: IpAddr,
}

/// What the server keeps for a session.
#[derive(Default)]
struct Session {
    transaction: Option<String>,
    human: Option<Human>,
}

// Each session is kept on the server, under a random id in its cookie.
static SESSIONS: LazyLock<Mutex<HashMap<String, Session>>> = LazyLock::new(Default::default);

/// 32 random bytes, as hex.
fn random_hex() -> String {
    let mut bytes = [0u8; 32];
    getrandom::fill(&mut bytes).expect("the system has a random source");
    bytes.iter().map(|byte| format!("{byte:02x}")).collect()
}

/// The request's session id, and the cookie to set when it's a new one.
fn session_of(headers: &HeaderMap) -> (String, Option<String>) {
    let mut sessions = SESSIONS.lock().unwrap();
    let cookies = headers.get_all("cookie").iter();
    let id = cookies
        .filter_map(|value| value.to_str().ok())
        .flat_map(|value| value.split(';'))
        .filter_map(|pair| pair.trim().strip_prefix("sid="))
        .find(|id| id.len() == 64 && id.bytes().all(|b| b.is_ascii_hexdigit()));
    if let Some(id) = id.filter(|id| sessions.contains_key(*id)) {
        return (id.to_owned(), None);
    }
    let fresh = random_hex();
    sessions.insert(fresh.clone(), Session::default());
    let cookie = format!("sid={fresh}; Path=/; HttpOnly; SameSite=Lax");
    (fresh, Some(cookie))
}

/// The visitor's IP address. Behind a load balancer or CDN, take it from the
/// header yours sets instead.
fn ip_of(peer: SocketAddr) -> IpAddr {
    peer.ip().to_canonical()
}

/// The visitor's User-Agent, for the log.
fn user_agent_of(headers: &HeaderMap) -> String {
    let value = headers
        .get("user-agent")
        .and_then(|value| value.to_str().ok());
    value.unwrap_or_default().to_owned()
}

/// The session's answer, if it's still fresh and was given for this IP
/// address. Otherwise None, and the session counts as unchecked.
fn checked(id: &str, ip: IpAddr) -> Option<Human> {
    let sessions = SESSIONS.lock().unwrap();
    let human = sessions.get(id)?.human.clone()?;
    (human.until > Instant::now() && human.ip == ip).then_some(human)
}

/// Sends an answer.
fn send(status: StatusCode, body: &str, headers: &[(HeaderName, &str)]) -> Response {
    let mut response = (status, body.to_owned()).into_response();
    let map = response.headers_mut();
    map.insert(
        CONTENT_TYPE,
        HeaderValue::from_static("text/html; charset=utf-8"),
    );
    for (name, value) in headers {
        if let Ok(value) = HeaderValue::from_str(value) {
            map.insert(name.clone(), value);
        }
    }
    response
}

/// True when the path is the prefix then one segment, as /products/1 is.
fn one_below(path: &str, prefix: &str) -> bool {
    path.strip_prefix(prefix)
        .is_some_and(|rest| !rest.is_empty() && !rest.contains('/'))
}

// Printed when the server starts, with links to follow up.
const FIND_OUT_MORE: &str = "Find out more:
\tThe Pipeline API: https://github.com/51Degrees/51degrees-rust/tree/main/pipeline-core
\tThis gate, explained: https://51degrees.com/documentation/_services__cloud__human_confidence.html
\tHuman Confidence quick start: https://51degrees.com/documentation/_human_confidence__quickstart.html
\tContact us: https://51degrees.com/contact-us";

/// Every request comes here, and leaves with the session's cookie when the
/// session is new.
async fn handle(ConnectInfo(peer): ConnectInfo<SocketAddr>, request: Request) -> Response {
    let (id, cookie) = session_of(request.headers());
    let mut response = answer(&id, ip_of(peer), request).await;
    if let Some(cookie) = cookie.and_then(|cookie| HeaderValue::from_str(&cookie).ok()) {
        response.headers_mut().insert(SET_COOKIE, cookie);
    }
    response
}

/// The answer to a request, for the session with this id.
async fn answer(id: &str, ip: IpAddr, request: Request) -> Response {
    let method = request.method().clone();
    let path = request.uri().path().to_owned();

    // The holding page posts the sealed value here.
    if method == Method::POST && path == "/human-check" {
        let user_agent = user_agent_of(request.headers());
        let form = Form::<HashMap<String, String>>::from_request(request, &()).await;
        let mut form = form.map(|Form(form)| form).unwrap_or_default();
        let sealed = form.remove("humanconfidence").unwrap_or_default();
        // Take the transaction value out of the session, so it's used once.
        let transaction = SESSIONS
            .lock()
            .unwrap()
            .get_mut(id)
            .and_then(|session| session.transaction.take());
        let answer = redeem(&sealed, transaction).await;
        if answer == "Low" {
            println!("Low: {ip} {user_agent}");
        }
        let human = Human {
            answer,
            until: Instant::now() + KEEP,
            ip,
        };
        if let Some(session) = SESSIONS.lock().unwrap().get_mut(id) {
            session.human = Some(human);
        }
        let ga4 = |name| form.get(name).map(String::as_str);
        send_to_ga4(answer, ga4("ga_client_id"), ga4("ga_session_id")).await;
        return StatusCode::NO_CONTENT.into_response();
    }

    // Pages for people. Unchecked sessions get the holding page first.
    if method == Method::GET && one_below(&path, "/products/") {
        let Some(human) = checked(id, ip) else {
            // A random value ties the sealed value the page gets to this session.
            let transaction = SESSIONS
                .lock()
                .unwrap()
                .entry(id.to_owned())
                .or_default()
                .transaction
                .get_or_insert_with(random_hex)
                .clone();
            return send(
                StatusCode::OK,
                &holding_page(&transaction),
                &[(CACHE_CONTROL, "no-store")],
            );
        };
        if human.answer == "High" {
            return send(StatusCode::OK, "Product page with prices", &[]);
        }
        let location = if human.answer == "Low" {
            "/automated-access"
        } else {
            "/challenge"
        };
        return send(StatusCode::FOUND, "", &[(LOCATION, location)]);
    }

    // APIs answer only sessions the gate has let in.
    if method == Method::GET && one_below(&path, "/api/prices/") {
        if checked(id, ip).map(|human| human.answer) != Some("High") {
            return send(StatusCode::FORBIDDEN, "", &[]);
        }
        let price = r#"{"price":19.99}"#;
        return send(StatusCode::OK, price, &[(CONTENT_TYPE, "application/json")]);
    }
    if method == Method::GET && path == "/challenge" {
        return send(
            StatusCode::OK,
            "Your CAPTCHA, sign-in, or notice goes here.",
            &[],
        );
    }
    if method == Method::GET && path == "/automated-access" {
        return send(
            StatusCode::OK,
            "This page is for people. To use our prices in software, ask us \
             about a data license.",
            &[],
        );
    }
    send(StatusCode::NOT_FOUND, "Not found", &[])
}

#[tokio::main]
async fn main() {
    let app = Router::new()
        .fallback(handle)
        // Reads a form body of up to 64 KB.
        .layer(DefaultBodyLimit::max(65536))
        .into_make_service_with_connect_info::<SocketAddr>();
    let listener = tokio::net::TcpListener::bind(("127.0.0.1", *PORT))
        .await
        .expect("the port is free");
    println!("Open http://localhost:{}/products/1", *PORT);
    println!("{FIND_OUT_MORE}");
    axum::serve(listener, app).await.expect("the server runs");
}
```
@endsnippet

# Step 2. Decide what each value gets

| Value | What it means | Pages | APIs |
| ------ | ------------- | ----- | ---- |
| High | High confidence that a person is reading the page. | Show the page. | Answer the call. |
| Medium | It could be a person or a script. | Challenge with a CAPTCHA, a sign-in, or a notice, [like ours](https://51degrees.com/suspicious). | Refuse with `403` until the visitor passes the challenge. |
| Low | Almost certainly no person is reading it. | Send the visitor to a page that says how to license your content or data, [like ours](https://51degrees.com/ai-notice), and log the visit. | Refuse with `403` and log the call. |
| No value | It couldn't be worked out. The response says why. | Treat it as Medium. | Refuse with `403`. |

Whenever the cloud gives a value, it's Low for a visitor whose User-Agent names a crawler. It's also Low for a request to the cloud that carries a Web Bot Auth signature. A crawler that never runs the script stays on the holding page, so your server never asks the cloud about it.

A Low visit is almost always software, so you can serve it something made for software rather than a page made for people. The examples refuse it, and these are the other treatments websites use, alone or together:

- **The page without what you sell.** A retailer serves the product page without prices and stock, a listing site answers a search with no contact details, and a publisher serves the first paragraph of the article.
- **Content for machines.** Serve the same content as Markdown or plain text instead of HTML, with no navigation, scripts, or ads, so software gets what it came for cheaply and your page for people stays as it is.
- **Your license terms.** Serve the terms the software has to accept to use your content, with a way to get a license. Ours is [the AI notice](https://51degrees.com/ai-notice). The Movement for an Open Web's [Search Only Contract](https://m4ow.uk/socw/3.txt) is a published set of terms any website can adopt, and the [robots.txt generator](https://51degrees.com/robots-txt) writes a robots.txt that cites it.
- **No ads.** Leave the ad slots empty, so nobody pays to show an ad to a script.
- **A block.** Refuse with `403`, as the example API does, and log the visit.

Whatever Low gets, send Medium somewhere a person can prove themselves, and let the search engines you want through by name.

The examples send Medium, and no value, to `/challenge` and Low to `/automated-access`, and the example price API refuses every session that is not High. Replace those two pages with your own. When a visitor passes your challenge, set the cached value to High so they can carry on.

The cloud's answer for a search engine crawler is Low, and one that never runs the script stays on the holding page. Either way, the gate keeps it from your pages unless you let it skip the gate. If your product pages must appear in search results, let genuine search engine crawlers skip the gate. [Google](https://developers.google.com/crawling/docs/crawlers-fetchers/verify-google-requests) and [Bing](https://www.bing.com/webmasters/help/how-to-verify-bingbot-3905dc26) explain how to check that a crawler really is theirs.

# If your edge can measure JA4, HTTP/2 and the IP address

Use this route only if your host's TLS terminator or load balancer reports the visitor's JA4 and HTTP/2 settings. Most don't, in which case stay with step 1. This route has no holding page. Your server sends what it measures to the cloud, and Human Confidence comes straight back. From there your server decides what each value gets, as in step 2.

1. When a session first asks for a protected page, the server asks the cloud. It posts a form to `%https://cloud.51degrees.com/api/v4/json`. The form holds your License Key as `license`, `values=derived.humanconfidence,derived.humanconfidencesource`, the visitor's headers, the visitor's JA4 as `ja4`, the visitor's HTTP/2 settings as `h2`, and the visitor's IP address as `client-ip`. The server reads `derived.humanconfidence` from the JSON response and caches it in the session, along with the visitor's IP address, JA4, and HTTP/2 settings.
2. Later requests for a protected page or API use the cached value for as long as the IP address, JA4, and HTTP/2 settings all match. If one of them is different, the session counts as unchecked. When that happens a page asks the cloud again, and the API refuses the call.

On this route your server sends the License Key in the form body, and the key stays on your server. Don't put the License Key in the URL or in a page. The examples take it from the `_51DEGREES_LICENSE_KEY` environment variable.

Your server has to give the cloud the visitor's JA4 and HTTP/2 settings (`h2`), as reported by your TLS terminator or load balancer, together with the visitor's IP address. Without those, the answer comes back with no value and the examples treat the visitor as Medium. The examples look for JA4 and `h2` in the request headers that the `_51DEGREES_JA4_HEADER` and `_51DEGREES_H2_HEADER` environment variables name. If yours reports them some other way, change the code at the point where the examples read them.

Things to check when you adapt the code:

- The server sends only the headers the cloud uses, as the 51Degrees SDKs do. Their names are the entries starting `header.` in the list at https://cloud.51degrees.com/api/v4/evidencekeys. Other headers, such as `Authorization`, stay on your server. Every example but PHP reads that list on its first check and keeps it. The PHP example reads it on every check, because PHP keeps nothing between requests, so cache it if you check often.
- A visitor can set `protocol`, `id.usage`, `id.email`, `id.salt`, `signature`, `signature-input`, and `signature-agent` to anything, so the server drops them once it has copied the headers. `protocol` describes the connection, and only your server knows that. Only send the `signature` headers if your own server verifies Web Bot Auth. The examples don't. With them dropped, the cloud never sees a Web Bot Auth signature on this route.
- The server sets `client-ip` last. A visitor's own `Client-IP` header can't then replace the address. If your site sits behind a load balancer or a CDN, make sure the address is the visitor's and not the load balancer's. Each example has a comment where this matters.
- Node.js writes IPv4 addresses in the form `::ffff:203.0.113.7`. The Node.js code removes the `::ffff:` part before sending the address.
- Make sure the headers that `_51DEGREES_JA4_HEADER` and `_51DEGREES_H2_HEADER` name come from your TLS terminator or load balancer, and that it replaces any the visitor sends. If it doesn't, a visitor could send their own. The examples also drop any `ja4` or `h2` header from the visitor before they add those values.

If the cloud can't be reached or takes longer than 2 seconds to answer a request, the visitor counts as Medium and gets your challenge (step 2). A check that also reads the evidence key list makes two requests, each with its own 2 second limit. When the cloud does answer but sends an error status, something that isn't JSON, or no value, the visitor gets your challenge too. The server also skips the cloud when the visitor's headers are larger than any browser sends, and the visitor gets your challenge. The example price API only answers sessions that are High, so it refuses calls until a check has worked.


@startsnippets
@showsnippet{dotnet,C#}
@showsnippet{java,Java}
@showsnippet{php,PHP}
@showsnippet{node,Node.js}
@showsnippet{python,Python}
@showsnippet{go,Go}
@showsnippet{rust,Rust}
@defaultsnippet{Choose a language to see the server code.}
@startsnippet{dotnet}
This needs the .NET 10 SDK and no packages. Make a web project, put this in its `Program.cs`, then run it with your License Key and the names of the two headers your TLS terminator sets.

```bash
dotnet new web -o HumanConfidenceJa4Gate
cd HumanConfidenceJa4Gate
_51DEGREES_LICENSE_KEY=YOUR_LICENSE_KEY _51DEGREES_JA4_HEADER=x-ja4 _51DEGREES_H2_HEADER=x-h2 dotnet run
```

```cs
// A Human Confidence gate for a host whose TLS terminator or load balancer
// reports the visitor's JA4 and HTTP/2 settings, using only ASP.NET Core.
// There is no holding page. The server sends what it measures to the
// cloud, and Human Confidence comes straight back. Run it, then open
// http://localhost:5151/products/1
//
//   _51DEGREES_LICENSE_KEY=... _51DEGREES_JA4_HEADER=x-ja4 \
//     _51DEGREES_H2_HEADER=x-h2 dotnet run
//
// Environment variables:
//   _51DEGREES_LICENSE_KEY         stays on the server
//   _51DEGREES_JA4_HEADER          the request header holding the JA4
//   _51DEGREES_H2_HEADER           the request header holding the HTTP/2
//                                  settings
//   _51DEGREES_CLOUD_ENDPOINT      the API base, ending /api/v4/
//   _51DEGREES_EXAMPLE_HTTP_PORTS  the port, 5151 unless set
using System.Collections.Concurrent;
using System.Net;
using System.Security.Cryptography;
using System.Text;
using System.Text.Json;
using System.Text.RegularExpressions;

var api = (Environment.GetEnvironmentVariable("_51DEGREES_CLOUD_ENDPOINT")
    is { Length: > 0 } endpoint ? endpoint
    : "https://cloud.51degrees.com/api/v4/").TrimEnd('/') + "/";
// Stays on the server.
var license = Environment.GetEnvironmentVariable("_51DEGREES_LICENSE_KEY") ?? "";
// The request headers your TLS terminator or load balancer puts the
// visitor's JA4 and HTTP/2 settings in. Without them the answer has no
// value.
var ja4Header = (Environment.GetEnvironmentVariable("_51DEGREES_JA4_HEADER")
    ?? "").ToLowerInvariant();
var h2Header = (Environment.GetEnvironmentVariable("_51DEGREES_H2_HEADER")
    ?? "").ToLowerInvariant();
var port = int.Parse((Environment.GetEnvironmentVariable(
    "_51DEGREES_EXAMPLE_HTTP_PORTS") is { Length: > 0 } ports ? ports
    : "5151").Split(',')[0]);
const string Values = "derived.humanconfidence,derived.humanconfidencesource";
const int KeepMinutes = 30; // ask the cloud again after 30 minutes
const int TimeoutSeconds = 2; // a slow cloud can't hold up the website longer
// Larger than any browser sends, never forwarded.
const int MaxBodyBytes = 16384;
// Headers on the cloud's list that a visitor can set to anything. They are
// never sent. protocol describes the connection, which only the server
// knows. Send the signature headers only if your server verifies Web Bot
// Auth.
string[] dropped = ["protocol", "id.usage", "id.email", "id.salt",
    "signature", "signature-input", "signature-agent"];

var cloud = new HttpClient { Timeout = TimeSpan.FromSeconds(TimeoutSeconds) };

// Calls the cloud, with a GET, or a POST of the form body when there is
// one. Returns the JSON answer, or null for an error status or an answer
// that isn't JSON. Throws only when the cloud can't be reached or doesn't
// answer in 2 seconds.
async Task<JsonElement?> Cloud(string path, string? body = null)
{
    using var response = body == null
        ? await cloud.GetAsync(api + path)
        : await cloud.PostAsync(api + path, new StringContent(body,
            Encoding.UTF8, "application/x-www-form-urlencoded"));
    var text = await response.Content.ReadAsStringAsync();
    if (response.IsSuccessStatusCode == false)
    {
        return null;
    }
    try
    {
        return JsonDocument.Parse(text).RootElement;
    }
    catch (JsonException)
    {
        return null;
    }
}

// The request headers the cloud uses, read on the first check and kept.
HashSet<string>? headerNames = null;

// The names of the request headers the cloud uses. Only these are sent.
// Null when the cloud gave no list.
async Task<HashSet<string>?> CloudHeaders()
{
    if (headerNames == null)
    {
        var keys = await Cloud("evidencekeys");
        if (keys is not { ValueKind: JsonValueKind.Array } list)
        {
            return null;
        }
        headerNames = list.EnumerateArray()
            .Where(k => k.ValueKind == JsonValueKind.String
                && k.GetString()!.StartsWith(
                    "header.", StringComparison.Ordinal))
            .Select(k => k.GetString()!.Substring(7).ToLowerInvariant())
            .ToHashSet();
    }
    return headerNames;
}

// The visitor's IP address, JA4 and HTTP/2 settings, as your server sees
// them. Behind a load balancer or CDN, take the address from the header
// yours sets instead.
Visitor VisitorOf(HttpContext context)
{
    var address = context.Connection.RemoteIpAddress ?? IPAddress.None;
    string? Header(string name) =>
        name.Length > 0 && context.Request.Headers[name].ToString()
            is { Length: > 0 } value ? value : null;
    return new Visitor(
        // An IPv4 visitor can arrive as an IPv6 address, ::ffff:a.b.c.d.
        (address.IsIPv4MappedToIPv6 ? address.MapToIPv4() : address).ToString(),
        Header(ja4Header),
        Header(h2Header));
}

// Asks the cloud for the visitor's Human Confidence. Medium when the cloud
// can't be reached or doesn't answer in time.
async Task<Human> HumanCheck(HttpContext context)
{
    var (ip, ja4, h2) = VisitorOf(context);
    var answer = "Medium"; // for an error status or an answer that isn't JSON
    try
    {
        var headers = await CloudHeaders();
        if (headers != null)
        {
            var evidence = new List<KeyValuePair<string, string>>();
            foreach (var (name, value) in context.Request.Headers)
            {
                var lower = name.ToLowerInvariant();
                if (headers.Contains(lower)
                    && dropped.Contains(lower) == false
                    // Only your TLS terminator's values count, never ones
                    // the visitor sends, and the address is added below.
                    && lower != "ja4" && lower != "h2" && lower != "client-ip")
                {
                    evidence.Add(new(lower, value.ToString()));
                }
            }
            if (ja4 != null) evidence.Add(new("ja4", ja4));
            if (h2 != null) evidence.Add(new("h2", h2));
            // The License Key goes in the body, never the URL.
            evidence.Add(new("license", license));
            evidence.Add(new("values", Values));
            // The connection's address, never one the visitor sends.
            evidence.Add(new("client-ip", ip));
            var body = string.Join("&", evidence.Select(p =>
                Uri.EscapeDataString(p.Key) + "="
                + Uri.EscapeDataString(p.Value)));
            // Larger than any browser sends. Never forwarded, treated as
            // Medium.
            var json = body.Length <= MaxBodyBytes
                ? await Cloud("json", body)
                : null;
            answer = json is { ValueKind: JsonValueKind.Object } root
                && root.TryGetProperty("derived", out var derived)
                && derived.ValueKind == JsonValueKind.Object
                && derived.TryGetProperty("humanconfidence", out var level)
                && level.ValueKind == JsonValueKind.String
                ? level.GetString()!
                : "Medium";
        }
    }
    catch (Exception e) when (e is HttpRequestException or TaskCanceledException)
    {
        // The cloud couldn't be reached in time, so the value is Medium.
        Console.Error.WriteLine($"51Degrees: {e.Message}");
        answer = "Medium";
    }
    if (answer == "Low")
    {
        Console.WriteLine($"Low: {ip} {context.Request.Headers.UserAgent}");
    }
    return new Human(answer, DateTimeOffset.UtcNow.AddMinutes(KeepMinutes),
        ip, ja4, h2);
}

// Each session is kept on the server, under a random id in its cookie.
var sessions = new ConcurrentDictionary<string, Session>();

// The request's session, or a new one with a cookie set on the response.
Session SessionOf(HttpContext context)
{
    if (context.Request.Cookies.TryGetValue("sid", out var id)
        && sessions.TryGetValue(id, out var known))
    {
        return known;
    }
    var fresh = Convert.ToHexString(RandomNumberGenerator.GetBytes(32))
        .ToLowerInvariant();
    var session = new Session();
    sessions[fresh] = session;
    context.Response.Cookies.Append("sid", fresh, new CookieOptions
    {
        Path = "/",
        HttpOnly = true,
        SameSite = SameSiteMode.Lax,
    });
    return session;
}

// The session's answer, if it's still fresh and was given for this IP
// address, JA4 and HTTP/2 settings. Otherwise null, and the session counts
// as unchecked.
Human? Checked(Session session, HttpContext context)
{
    var (ip, ja4, h2) = VisitorOf(context);
    return session.Human is { } human && human.Until > DateTimeOffset.UtcNow
        && human.Ip == ip && human.Ja4 == ja4 && human.H2 == h2
        ? human
        : null;
}

// Sends an answer.
static Task Send(HttpResponse response, int status, string body,
    params (string Name, string Value)[] headers)
{
    response.StatusCode = status;
    response.ContentType = "text/html; charset=utf-8";
    foreach (var (name, value) in headers)
    {
        response.Headers[name] = value;
    }
    // A 204 answer has no body, so nothing is written for an empty one.
    return body.Length == 0 ? Task.CompletedTask : response.WriteAsync(body);
}

// Printed when the server starts, with links to follow up.
const string FindOutMore = """
Find out more:
	The Pipeline API: https://github.com/51Degrees/51degrees-dotnet/tree/main/pipeline
	This gate, explained: https://51degrees.com/documentation/_services__cloud__human_confidence.html
	Human Confidence quick start: https://51degrees.com/documentation/_human_confidence__quickstart.html
	Contact us: https://51degrees.com/contact-us
""";

var builder = WebApplication.CreateBuilder(args);
builder.WebHost.UseUrls($"http://localhost:{port}");
// Only warnings and errors from ASP.NET Core, so the gate's own lines show.
builder.Logging.AddFilter("Microsoft", LogLevel.Warning);
var app = builder.Build();

app.Run(async context =>
{
    var session = SessionOf(context);
    var request = context.Request;
    var path = request.Path.Value ?? "";

    // Pages for people. Unchecked sessions are checked first.
    if (HttpMethods.IsGet(request.Method)
        && Regex.IsMatch(path, "^/products/[^/]+$"))
    {
        var human = Checked(session, context);
        if (human == null)
        {
            human = await HumanCheck(context);
            session.Human = human;
        }
        if (human.Answer == "High")
        {
            await Send(context.Response, 200, "Product page with prices");
            return;
        }
        await Send(context.Response, 302, "", ("Location",
            human.Answer == "Low" ? "/automated-access" : "/challenge"));
        return;
    }

    // APIs answer only sessions the gate has let in.
    if (HttpMethods.IsGet(request.Method)
        && Regex.IsMatch(path, "^/api/prices/[^/]+$"))
    {
        if (Checked(session, context)?.Answer != "High")
        {
            await Send(context.Response, 403, "");
            return;
        }
        await Send(context.Response, 200,
            JsonSerializer.Serialize(new { price = 19.99 }),
            ("Content-Type", "application/json"));
        return;
    }
    if (HttpMethods.IsGet(request.Method) && path == "/challenge")
    {
        await Send(context.Response, 200,
            "Your CAPTCHA, sign-in, or notice goes here.");
        return;
    }
    if (HttpMethods.IsGet(request.Method) && path == "/automated-access")
    {
        await Send(context.Response, 200, "This page is for people. To use "
            + "our prices in software, ask us about a data license.");
        return;
    }
    await Send(context.Response, 404, "Not found");
});

app.Lifetime.ApplicationStarted.Register(() =>
{
    Console.WriteLine($"Open http://localhost:{port}/products/1");
    Console.WriteLine(FindOutMore);
});
app.Run();

// What the server keeps for each session.
class Session
{
    // The answer, once the session has been checked.
    public Human? Human { get; set; }
}

// What the server saw of the visitor.
record Visitor(string Ip, string? Ja4, string? H2);

// An answer, kept until a time, for the IP address, JA4 and HTTP/2
// settings it was given for.
record Human(string Answer, DateTimeOffset Until, string Ip, string? Ja4,
    string? H2);
```
@endsnippet
@startsnippet{java}
This needs Java 11 or later and the `org.json` library. Save it as `HumanConfidenceJa4Gate.java`, download `json-20231013.jar` from Maven Central into the same folder, then run it with your License Key and the names of the two headers your TLS terminator sets.

```bash
_51DEGREES_LICENSE_KEY=YOUR_LICENSE_KEY _51DEGREES_JA4_HEADER=x-ja4 _51DEGREES_H2_HEADER=x-h2 java -cp json-20231013.jar HumanConfidenceJa4Gate.java
```

```java
// A Human Confidence gate for a host whose TLS terminator or load balancer
// reports the visitor's JA4 and HTTP/2 settings, using the JDK's own HTTP
// server and org.json. There is no holding page. The server sends what it
// measures to the cloud, and Human Confidence comes straight back. Run it,
// then open http://localhost:5151/products/1
//
//   _51DEGREES_LICENSE_KEY=... _51DEGREES_JA4_HEADER=x-ja4 \
//     _51DEGREES_H2_HEADER=x-h2 \
//     java -cp json-20231013.jar HumanConfidenceJa4Gate.java
//
// Environment variables:
//   _51DEGREES_LICENSE_KEY         stays on the server
//   _51DEGREES_JA4_HEADER          the request header holding the JA4
//   _51DEGREES_H2_HEADER           the request header holding the HTTP/2
//                                  settings
//   _51DEGREES_CLOUD_ENDPOINT      the API base, ending /api/v4/
//   _51DEGREES_EXAMPLE_HTTP_PORTS  the port, 5151 unless set
package fiftyone.devicedetection.examples.web;

import com.sun.net.httpserver.HttpExchange;
import com.sun.net.httpserver.HttpServer;
import org.json.JSONArray;
import org.json.JSONException;
import org.json.JSONObject;
import org.json.JSONTokener;

import java.io.ByteArrayOutputStream;
import java.io.IOException;
import java.io.InputStream;
import java.io.OutputStream;
import java.io.UnsupportedEncodingException;
import java.net.HttpURLConnection;
import java.net.InetAddress;
import java.net.InetSocketAddress;
import java.net.URI;
import java.net.URLEncoder;
import java.nio.charset.StandardCharsets;
import java.security.SecureRandom;
import java.util.Arrays;
import java.util.HashSet;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Objects;
import java.util.Set;
import java.util.concurrent.ConcurrentHashMap;
import java.util.concurrent.Executors;
import java.util.regex.Matcher;
import java.util.regex.Pattern;

public class HumanConfidenceJa4Gate {

    static final String CLOUD = env("_51DEGREES_CLOUD_ENDPOINT",
            "https://cloud.51degrees.com/api/v4/").replaceAll("/+$", "") + "/";
    static final String LICENSE =
            env("_51DEGREES_LICENSE_KEY", ""); // stays on the server
    // The request headers your TLS terminator or load balancer puts the
    // visitor's JA4 and HTTP/2 settings in. Without them the answer has no
    // value.
    static final String JA4_HEADER = env("_51DEGREES_JA4_HEADER", "");
    static final String H2_HEADER = env("_51DEGREES_H2_HEADER", "");
    static final int PORT = Integer.parseInt(
            env("_51DEGREES_EXAMPLE_HTTP_PORTS", "5151").split(",")[0].trim());
    static final String VALUES =
            "derived.humanconfidence,derived.humanconfidencesource";
    static final long KEEP_MS = 30L * 60 * 1000; // ask the cloud again after 30 minutes
    static final int TIMEOUT_MS = 2000; // a slow cloud can't hold up the website longer
    static final int MAX_BODY = 16384; // larger than any browser sends, never forwarded
    // Headers on the cloud's list that a visitor can set to anything. They are
    // never sent. protocol describes the connection, which only the server
    // knows. Send the signature headers only if your server verifies Web Bot
    // Auth.
    static final List<String> DROPPED = Arrays.asList("protocol", "id.usage",
            "id.email", "id.salt", "signature", "signature-input",
            "signature-agent");

    /**
     * Calls the cloud, with a GET, or a POST of the form body when there is
     * one.
     *
     * @param path the path after the API base
     * @param body the form body, or null
     * @return the JSON answer, or null for an error status or an answer that
     * isn't JSON
     * @throws IOException only when the cloud can't be reached or doesn't
     * answer in 2 seconds
     */
    static Object cloud(String path, String body) throws IOException {
        HttpURLConnection connection = (HttpURLConnection)
                URI.create(CLOUD + path).toURL().openConnection();
        connection.setConnectTimeout(TIMEOUT_MS);
        connection.setReadTimeout(TIMEOUT_MS);
        if (body != null) {
            connection.setRequestMethod("POST");
            connection.setDoOutput(true);
            connection.setRequestProperty("Content-Type",
                    "application/x-www-form-urlencoded");
            try (OutputStream out = connection.getOutputStream()) {
                out.write(body.getBytes(StandardCharsets.UTF_8));
            }
        }
        if (connection.getResponseCode() / 100 != 2) {
            connection.disconnect();
            return null;
        }
        String text = readAll(connection.getInputStream());
        try {
            return new JSONTokener(text).nextValue();
        } catch (JSONException e) {
            return null;
        }
    }

    // The request headers the cloud uses, read on the first check and kept.
    static volatile Set<String> headerNames;

    /**
     * The names of the request headers the cloud uses. Only these are sent.
     *
     * @return the names, or null when the cloud gave no list
     * @throws IOException when the cloud can't be reached in time
     */
    static Set<String> cloudHeaders() throws IOException {
        if (headerNames == null) {
            Object keys = cloud("evidencekeys", null);
            if (keys instanceof JSONArray == false) {
                return null;
            }
            Set<String> names = new HashSet<>();
            for (Object key : (JSONArray) keys) {
                if (key instanceof String && ((String) key).startsWith("header.")) {
                    names.add(((String) key).substring(7).toLowerCase(Locale.ROOT));
                }
            }
            headerNames = names;
        }
        return headerNames;
    }

    /** What the server saw of the visitor. */
    static final class Visitor {
        final String ip;
        final String ja4;
        final String h2;

        Visitor(String ip, String ja4, String h2) {
            this.ip = ip;
            this.ja4 = ja4;
            this.h2 = h2;
        }
    }

    /**
     * The visitor's IP address, JA4 and HTTP/2 settings, as your server sees
     * them. Behind a load balancer or CDN, take the address from the header
     * yours sets instead.
     *
     * @param exchange the request
     * @return what was seen
     */
    static Visitor visitor(HttpExchange exchange) {
        return new Visitor(
                exchange.getRemoteAddress().getAddress().getHostAddress(),
                header(exchange, JA4_HEADER),
                header(exchange, H2_HEADER));
    }

    /**
     * A request header's value.
     *
     * @param exchange the request
     * @param name the header's name, or empty for none
     * @return the value, or null when there is none
     */
    static String header(HttpExchange exchange, String name) {
        String value = name.isEmpty() ? null
                : exchange.getRequestHeaders().getFirst(name);
        return value == null || value.isEmpty() ? null : value;
    }

    /**
     * Asks the cloud for the visitor's Human Confidence.
     *
     * @param exchange the request
     * @return the answer to keep in the session. Medium when the cloud can't
     * be reached or doesn't answer in time
     */
    static Human humanCheck(HttpExchange exchange) {
        Visitor visitor = visitor(exchange);
        String answer = "Medium"; // for an error status or an answer that isn't JSON
        try {
            Set<String> headers = cloudHeaders();
            if (headers != null) {
                Map<String, String> evidence = new LinkedHashMap<>();
                for (Map.Entry<String, List<String>> header
                        : exchange.getRequestHeaders().entrySet()) {
                    String name = header.getKey().toLowerCase(Locale.ROOT);
                    if (headers.contains(name)) {
                        evidence.put(name, String.join(", ", header.getValue()));
                    }
                }
                evidence.keySet().removeAll(DROPPED);
                // Only your TLS terminator's values count, never ones the visitor
                // sends.
                evidence.remove("ja4");
                evidence.remove("h2");
                if (visitor.ja4 != null) {
                    evidence.put("ja4", visitor.ja4);
                }
                if (visitor.h2 != null) {
                    evidence.put("h2", visitor.h2);
                }
                // The License Key goes in the body, never the URL.
                evidence.put("license", LICENSE);
                evidence.put("values", VALUES);
                // Set last, so no header can replace it.
                evidence.remove("client-ip");
                evidence.put("client-ip", visitor.ip);
                StringBuilder body = new StringBuilder();
                for (Map.Entry<String, String> pair : evidence.entrySet()) {
                    body.append(body.length() == 0 ? "" : "&")
                            .append(encode(pair.getKey())).append('=')
                            .append(encode(pair.getValue()));
                }
                // Larger than any browser sends. Never forwarded, treated as
                // Medium.
                Object json = body.length() <= MAX_BODY
                        ? cloud("json", body.toString())
                        : null;
                JSONObject derived = json instanceof JSONObject
                        ? ((JSONObject) json).optJSONObject("derived")
                        : null;
                answer = derived != null
                        && derived.opt("humanconfidence") instanceof String
                        ? derived.getString("humanconfidence")
                        : "Medium";
            }
        } catch (IOException e) {
            // The cloud couldn't be reached in time, so the value is Medium.
            System.err.println("51Degrees: " + e.getMessage());
            answer = "Medium";
        }
        if (answer.equals("Low")) {
            System.out.println("Low: " + visitor.ip + " "
                    + exchange.getRequestHeaders().getFirst("User-Agent"));
        }
        return new Human(answer, System.currentTimeMillis() + KEEP_MS, visitor);
    }

    /** What the server keeps for each session. */
    static final class Session {
        /** The answer, once the session has been checked. */
        volatile Human human;
    }

    /**
     * An answer, kept until a time, for the IP address, JA4 and HTTP/2
     * settings it was given for.
     */
    static final class Human {
        final String answer;
        final long until;
        final Visitor visitor;

        Human(String answer, long until, Visitor visitor) {
            this.answer = answer;
            this.until = until;
            this.visitor = visitor;
        }
    }

    // Each session is kept on the server, under a random id in its cookie.
    static final Map<String, Session> SESSIONS = new ConcurrentHashMap<>();
    static final Pattern SESSION_ID =
            Pattern.compile("(?:^|;\\s*)sid=([0-9a-f]{64})");
    static final SecureRandom RANDOM = new SecureRandom();

    /**
     * The request's session, or a new one with a cookie set on the response.
     *
     * @param exchange the request and its response
     * @return the session
     */
    static Session sessionOf(HttpExchange exchange) {
        String cookie = exchange.getRequestHeaders().getFirst("Cookie");
        Matcher id = SESSION_ID.matcher(cookie == null ? "" : cookie);
        if (id.find() && SESSIONS.containsKey(id.group(1))) {
            return SESSIONS.get(id.group(1));
        }
        byte[] bytes = new byte[32];
        RANDOM.nextBytes(bytes);
        StringBuilder fresh = new StringBuilder();
        for (byte b : bytes) {
            fresh.append(String.format("%02x", b));
        }
        Session session = new Session();
        SESSIONS.put(fresh.toString(), session);
        exchange.getResponseHeaders().add("Set-Cookie",
                "sid=" + fresh + "; Path=/; HttpOnly; SameSite=Lax");
        return session;
    }

    /**
     * The session's answer, if it's still fresh and was given for this IP
     * address, JA4 and HTTP/2 settings. Otherwise null, and the session counts
     * as unchecked.
     *
     * @param session the session
     * @param exchange the request
     * @return the answer
     */
    static Human checked(Session session, HttpExchange exchange) {
        Human human = session.human;
        Visitor visitor = visitor(exchange);
        return human != null && human.until > System.currentTimeMillis()
                && human.visitor.ip.equals(visitor.ip)
                && Objects.equals(human.visitor.ja4, visitor.ja4)
                && Objects.equals(human.visitor.h2, visitor.h2)
                ? human
                : null;
    }

    /**
     * Sends an answer.
     *
     * @param exchange the request and its response
     * @param status the status code
     * @param body the body
     * @param headers more headers, as name and value pairs
     * @throws IOException when the visitor has gone
     */
    static void send(HttpExchange exchange, int status, String body,
            String... headers) throws IOException {
        exchange.getResponseHeaders().set("Content-Type",
                "text/html; charset=utf-8");
        for (int i = 0; i + 1 < headers.length; i += 2) {
            exchange.getResponseHeaders().set(headers[i], headers[i + 1]);
        }
        byte[] bytes = body.getBytes(StandardCharsets.UTF_8);
        // An empty answer has no body.
        exchange.sendResponseHeaders(status, bytes.length == 0 ? -1 : bytes.length);
        try (OutputStream out = exchange.getResponseBody()) {
            out.write(bytes);
        }
    }

    /**
     * The text of a stream, read to its end.
     *
     * @param in the stream
     * @return the text
     * @throws IOException when the stream can't be read
     */
    static String readAll(InputStream in) throws IOException {
        try (InputStream stream = in) {
            ByteArrayOutputStream out = new ByteArrayOutputStream();
            byte[] buffer = new byte[8192];
            for (int count; (count = stream.read(buffer)) > 0; ) {
                out.write(buffer, 0, count);
            }
            return new String(out.toByteArray(), StandardCharsets.UTF_8);
        }
    }

    /**
     * Encodes a value for a form body.
     *
     * @param value the value
     * @return the encoded value
     */
    static String encode(String value) {
        try {
            return URLEncoder.encode(value, "UTF-8");
        } catch (UnsupportedEncodingException e) {
            throw new IllegalStateException(e);
        }
    }

    /**
     * An environment variable, or a default when it's not set.
     *
     * @param name the variable's name
     * @param fallback the default
     * @return the value
     */
    static String env(String name, String fallback) {
        String value = System.getenv(name);
        return value == null || value.isEmpty() ? fallback : value;
    }

    // Printed when the server starts, with links to follow up.
    static final String FIND_OUT_MORE = String.join("\n",
            "Find out more:",
            "\tThe Pipeline API: https://github.com/51Degrees/51degrees-java/tree/main/pipeline",
            "\tThis gate, explained: https://51degrees.com/documentation/_services__cloud__human_confidence.html",
            "\tHuman Confidence quick start: https://51degrees.com/documentation/_human_confidence__quickstart.html",
            "\tContact us: https://51degrees.com/contact-us");

    /**
     * Answers one request.
     *
     * @param exchange the request and its response
     * @throws IOException when the visitor has gone
     */
    static void handle(HttpExchange exchange) throws IOException {
        Session session = sessionOf(exchange);
        String method = exchange.getRequestMethod();
        String path = exchange.getRequestURI().getPath();

        // Pages for people. Unchecked sessions are checked first.
        if (method.equals("GET") && path.matches("/products/[^/]+")) {
            Human human = checked(session, exchange);
            if (human == null) {
                human = humanCheck(exchange);
                session.human = human;
            }
            if (human.answer.equals("High")) {
                send(exchange, 200, "Product page with prices");
                return;
            }
            send(exchange, 302, "", "Location",
                    human.answer.equals("Low") ? "/automated-access" : "/challenge");
            return;
        }

        // APIs answer only sessions the gate has let in.
        if (method.equals("GET") && path.matches("/api/prices/[^/]+")) {
            Human human = checked(session, exchange);
            if (human == null || human.answer.equals("High") == false) {
                send(exchange, 403, "");
                return;
            }
            send(exchange, 200, new JSONObject().put("price", 19.99).toString(),
                    "Content-Type", "application/json");
            return;
        }
        if (method.equals("GET") && path.equals("/challenge")) {
            send(exchange, 200, "Your CAPTCHA, sign-in, or notice goes here.");
            return;
        }
        if (method.equals("GET") && path.equals("/automated-access")) {
            send(exchange, 200, "This page is for people. To use our prices in "
                    + "software, ask us about a data license.");
            return;
        }
        send(exchange, 404, "Not found");
    }

    /**
     * Starts the server, which runs until the process is stopped.
     *
     * @param args not used
     * @throws IOException when the port can't be used
     */
    public static void main(String[] args) throws IOException {
        HttpServer server = HttpServer.create(new InetSocketAddress(
                InetAddress.getLoopbackAddress(), PORT), 0);
        server.createContext("/", HumanConfidenceJa4Gate::handle);
        // Each request on its own thread, so a slow cloud holds up only its own.
        server.setExecutor(Executors.newCachedThreadPool());
        server.start();
        System.out.println("Open http://localhost:" + PORT + "/products/1");
        System.out.println(FIND_OUT_MORE);
    }
}
```
@endsnippet
@startsnippet{php}
It needs no packages, and was tested with PHP 8.4. Save it as `HumanConfidenceJa4Gate.php`, then run it with your License Key and the names of the two headers your TLS terminator sets.

```bash
_51DEGREES_LICENSE_KEY=YOUR_LICENSE_KEY _51DEGREES_JA4_HEADER=x-ja4 _51DEGREES_H2_HEADER=x-h2 php HumanConfidenceJa4Gate.php
```

```php
<?php
// A Human Confidence gate for a host whose TLS terminator or load balancer
// reports the visitor's JA4 and HTTP/2 settings, using only PHP and its
// curl extension. There is no holding page. The server sends what it
// measures to the cloud, and Human Confidence comes straight back. Run it,
// then open http://localhost:5151/products/1
//
//   _51DEGREES_LICENSE_KEY=... _51DEGREES_JA4_HEADER=x-ja4 \
//     _51DEGREES_H2_HEADER=x-h2 php HumanConfidenceJa4Gate.php
//
// It starts PHP's built-in web server with this file as the router, as
// php -S localhost:5151 HumanConfidenceJa4Gate.php does.
//
// Environment variables:
//   _51DEGREES_LICENSE_KEY         stays on the server
//   _51DEGREES_JA4_HEADER          the request header holding the JA4
//   _51DEGREES_H2_HEADER           the request header holding the HTTP/2
//                                  settings
//   _51DEGREES_CLOUD_ENDPOINT      the API base, ending /api/v4/
//   _51DEGREES_EXAMPLE_HTTP_PORTS  the port, 5151 unless set

define('CLOUD', rtrim(getenv('_51DEGREES_CLOUD_ENDPOINT') ?:
    'https://cloud.51degrees.com/api/v4/', '/') . '/');
define('LICENSE', (string) getenv('_51DEGREES_LICENSE_KEY')); // stays on the server
// The request headers your TLS terminator or load balancer puts the
// visitor's JA4 and HTTP/2 settings in. Without them the answer has no
// value.
define('JA4_HEADER', strtolower((string) getenv('_51DEGREES_JA4_HEADER')));
define('H2_HEADER', strtolower((string) getenv('_51DEGREES_H2_HEADER')));
define('PORT', (int) explode(',', getenv('_51DEGREES_EXAMPLE_HTTP_PORTS') ?: '5151')[0]);
const VALUES = 'derived.humanconfidence,derived.humanconfidencesource';
const KEEP_SECONDS = 30 * 60; // ask the cloud again after 30 minutes
const TIMEOUT_MS = 2000; // a slow cloud can't hold up the website longer
const MAX_BODY = 16384; // larger than any browser sends, never forwarded
// Headers on the cloud's list that a visitor can set to anything. They are
// never sent. protocol describes the connection, which only the server
// knows. Send the signature headers only if your server verifies Web Bot
// Auth.
const DROPPED = ['protocol', 'id.usage', 'id.email', 'id.salt',
    'signature', 'signature-input', 'signature-agent'];

/**
 * Calls the cloud, with a GET, or a POST of the form body when there is one.
 *
 * @param string $path the path after the API base
 * @param null|string $body the form body to post
 * @return mixed the JSON answer, or null for an error status or an answer
 * that isn't JSON
 * @throws RuntimeException only when the cloud can't be reached or doesn't
 * answer in 2 seconds
 */
function cloud(string $path, ?string $body = null)
{
    $curl = curl_init(CLOUD . $path);
    curl_setopt_array($curl, [
        CURLOPT_TIMEOUT_MS => TIMEOUT_MS,
        CURLOPT_NOSIGNAL => true,
        CURLOPT_RETURNTRANSFER => true
    ]);
    if ($body !== null) {
        curl_setopt($curl, CURLOPT_POSTFIELDS, $body);
    }
    $text = curl_exec($curl);
    if (!is_string($text)) {
        throw new RuntimeException(curl_error($curl));
    }
    $status = curl_getinfo($curl, CURLINFO_RESPONSE_CODE);
    if ($status < 200 || $status > 299) {
        return null;
    }

    return json_decode($text, true);
}

/**
 * The names of the request headers the cloud uses. Only these are sent.
 * PHP keeps nothing between requests, so they are read on each check.
 *
 * @return null|array<string> the names, or null when the cloud gave no list
 */
function cloudHeaders(): ?array
{
    $keys = cloud('evidencekeys');
    if (!is_array($keys)) {
        return null;
    }
    $names = [];
    foreach ($keys as $key) {
        if (is_string($key) && strpos($key, 'header.') === 0) {
            $names[] = strtolower(substr($key, 7));
        }
    }

    return $names;
}

/**
 * The visitor's IP address, JA4 and HTTP/2 settings, as your server sees
 * them. Behind a load balancer or CDN, take the address from the header
 * yours sets instead.
 *
 * @param array<string, string> $headers the request headers, named in
 * lower case
 * @return array{ip: string, ja4: null|string, h2: null|string} what was seen
 */
function visitor(array $headers): array
{
    return [
        'ip' => $_SERVER['REMOTE_ADDR'],
        'ja4' => (JA4_HEADER !== '' ? $headers[JA4_HEADER] ?? '' : '') ?: null,
        'h2' => (H2_HEADER !== '' ? $headers[H2_HEADER] ?? '' : '') ?: null
    ];
}

/**
 * Asks the cloud for the visitor's Human Confidence.
 *
 * @param array<string, string> $headers the request headers, named in
 * lower case
 * @return array<string, mixed> the answer to keep in the session. Medium
 * when the cloud can't be reached or doesn't answer in time
 */
function humanCheck(array $headers): array
{
    $seen = visitor($headers);
    $answer = 'Medium'; // for an error status or an answer that isn't JSON

    try {
        $names = cloudHeaders();
        if ($names !== null) {
            $evidence = array_intersect_key($headers, array_flip($names));
            foreach (DROPPED as $name) {
                unset($evidence[$name]);
            }
            // Only your TLS terminator's values count, never ones the
            // visitor sends.
            unset($evidence['ja4'], $evidence['h2']);
            if ($seen['ja4'] !== null) {
                $evidence['ja4'] = $seen['ja4'];
            }
            if ($seen['h2'] !== null) {
                $evidence['h2'] = $seen['h2'];
            }
            // The License Key goes in the body, never the URL.
            $evidence['license'] = LICENSE;
            $evidence['values'] = VALUES;
            unset($evidence['client-ip']);
            $evidence['client-ip'] = $seen['ip']; // set last, so no header can replace it
            $body = http_build_query($evidence);
            // Larger than any browser sends. Never forwarded, treated as Medium.
            $json = strlen($body) <= MAX_BODY ? cloud('json', $body) : null;
            $value = $json['derived']['humanconfidence'] ?? null;
            $answer = is_string($value) ? $value : 'Medium';
        }
    } catch (RuntimeException $error) {
        // The cloud couldn't be reached in time, so the value is Medium.
        error_log('51Degrees: ' . $error->getMessage());
        $answer = 'Medium';
    }
    if ($answer === 'Low') {
        error_log('Low: ' . $seen['ip'] . ' ' . ($headers['user-agent'] ?? ''));
    }

    return ['answer' => $answer, 'until' => time() + KEEP_SECONDS] + $seen;
}

/**
 * Each session is kept on the server, under a random id in its cookie. A
 * cookie naming no session the server keeps gets a new one.
 */
class Sessions extends SessionHandler implements SessionUpdateTimestampHandlerInterface
{
    public function create_sid(): string
    {
        return bin2hex(random_bytes(32));
    }

    public function validateId($id): bool
    {
        return preg_match('/^[0-9a-f]{64}$/', $id) === 1 && $this->read($id) !== '';
    }

    public function updateTimestamp($id, $data): bool
    {
        return $this->write($id, $data);
    }
}

/**
 * Starts the request's session, or a new one with a cookie set on the
 * response.
 */
function startSession(): void
{
    ini_set('session.use_strict_mode', '1');
    session_set_save_handler(new Sessions(), true);
    session_name('sid');
    session_set_cookie_params(['path' => '/', 'httponly' => true, 'samesite' => 'Lax']);
    // The pages set their own Cache-Control, so PHP adds none.
    session_cache_limiter('');
    session_start();
}

/**
 * The session's answer, if it's still fresh and was given for this IP
 * address, JA4 and HTTP/2 settings. Otherwise null, and the session
 * counts as unchecked.
 *
 * @param array<string, string> $headers the request headers, named in
 * lower case
 * @return null|array<string, mixed> the answer
 */
function checked(array $headers): ?array
{
    $human = $_SESSION['human'] ?? null;
    $seen = visitor($headers);

    return is_array($human) && $human['until'] > time() && $human['ip'] === $seen['ip'] &&
        $human['ja4'] === $seen['ja4'] && $human['h2'] === $seen['h2']
        ? $human
        : null;
}

/**
 * Sends an answer.
 *
 * @param int $status the status code
 * @param string $body the body
 * @param array<string, string> $headers more headers
 */
function send(int $status, string $body, array $headers = []): void
{
    http_response_code($status);
    foreach (array_merge(['Content-Type' => 'text/html; charset=utf-8'], $headers) as $name => $value) {
        header("{$name}: {$value}");
    }
    echo $body;
}

// Printed when the server starts, with links to follow up.
const FIND_OUT_MORE = "Find out more:\n" .
    "\tThe Pipeline API: https://github.com/51Degrees/51degrees-php/tree/main/pipeline\n" .
    "\tThis gate, explained: https://51degrees.com/documentation/_services__cloud__human_confidence.html\n" .
    "\tHuman Confidence quick start: https://51degrees.com/documentation/_human_confidence__quickstart.html\n" .
    "\tContact us: https://51degrees.com/contact-us";

/**
 * Answers the request PHP's built-in web server routed to this file.
 */
function serve(): void
{
    startSession();
    $headers = array_change_key_case(getallheaders(), CASE_LOWER);
    $method = $_SERVER['REQUEST_METHOD'];
    $path = (string) parse_url($_SERVER['REQUEST_URI'], PHP_URL_PATH);

    // Pages for people. Unchecked sessions are checked first.
    if ($method === 'GET' && preg_match('~^/products/[^/]+$~', $path) === 1) {
        $human = checked($headers);
        if ($human === null) {
            $human = humanCheck($headers);
            $_SESSION['human'] = $human;
        }
        if ($human['answer'] === 'High') {
            send(200, 'Product page with prices');

            return;
        }
        send(302, '', [
            'Location' => $human['answer'] === 'Low' ? '/automated-access' : '/challenge'
        ]);

        return;
    }

    // APIs answer only sessions the gate has let in.
    if ($method === 'GET' && preg_match('~^/api/prices/[^/]+$~', $path) === 1) {
        if ((checked($headers)['answer'] ?? null) !== 'High') {
            send(403, '');

            return;
        }
        send(200, (string) json_encode(['price' => 19.99]), ['Content-Type' => 'application/json']);

        return;
    }
    if ($method === 'GET' && $path === '/challenge') {
        send(200, 'Your CAPTCHA, sign-in, or notice goes here.');

        return;
    }
    if ($method === 'GET' && $path === '/automated-access') {
        send(200, 'This page is for people. To use our prices in ' .
            'software, ask us about a data license.');

        return;
    }
    send(404, 'Not found');
}

if (PHP_SAPI === 'cli') {
    // Run with php, start PHP's built-in web server with this file as the
    // router.
    echo 'Open http://localhost:' . PORT . "/products/1\n" . FIND_OUT_MORE . "\n";
    exit(proc_close(proc_open([PHP_BINARY, '-S', 'localhost:' . PORT, __FILE__], [], $pipes)));
}
serve();
```
@endsnippet
@startsnippet{node}
This needs Node.js 22 or later and no packages. Save it as `server.js`, then run it with your License Key and the names of the two headers your TLS terminator sets.

```bash
_51DEGREES_LICENSE_KEY=YOUR_LICENSE_KEY _51DEGREES_JA4_HEADER=x-ja4 _51DEGREES_H2_HEADER=x-h2 node server.js
```

```js
// A Human Confidence gate for a host whose TLS terminator or load balancer
// reports the visitor's JA4 and HTTP/2 settings, using only Node.js. There
// is no holding page. The server sends what it measures to the cloud, and
// Human Confidence comes straight back. Run it, then open
// http://localhost:5151/products/1
//
//   _51DEGREES_LICENSE_KEY=... _51DEGREES_JA4_HEADER=x-ja4 \
//     _51DEGREES_H2_HEADER=x-h2 node server.js
//
// Environment variables:
//   _51DEGREES_LICENSE_KEY         stays on the server
//   _51DEGREES_JA4_HEADER          the request header holding the JA4
//   _51DEGREES_H2_HEADER           the request header holding the HTTP/2
//                                  settings
//   _51DEGREES_CLOUD_ENDPOINT      the API base, ending /api/v4/
//   _51DEGREES_EXAMPLE_HTTP_PORTS  the port, 5151 unless set
const { randomBytes } = require('crypto');
const { createServer } = require('http');

const CLOUD = (process.env._51DEGREES_CLOUD_ENDPOINT ||
  'https://cloud.51degrees.com/api/v4/').replace(/\/*$/, '/');
const LICENSE = process.env._51DEGREES_LICENSE_KEY; // stays on the server
// The request headers your TLS terminator or load balancer puts the
// visitor's JA4 and HTTP/2 settings in. Without them the answer has no
// value.
const JA4_HEADER = (process.env._51DEGREES_JA4_HEADER || '').toLowerCase();
const H2_HEADER = (process.env._51DEGREES_H2_HEADER || '').toLowerCase();
const PORT = Number(
  (process.env._51DEGREES_EXAMPLE_HTTP_PORTS || '5151').split(',')[0]);
const VALUES = 'derived.humanconfidence,derived.humanconfidencesource';
const KEEP_MS = 30 * 60 * 1000; // ask the cloud again after 30 minutes
const TIMEOUT_MS = 2000; // a slow cloud can't hold up the website longer
const MAX_BODY = 16384; // larger than any browser sends, never forwarded
// Headers on the cloud's list that a visitor can set to anything. They are
// never sent. protocol describes the connection, which only the server
// knows. Send the signature headers only if your server verifies Web Bot
// Auth.
const DROPPED = ['protocol', 'id.usage', 'id.email', 'id.salt',
  'signature', 'signature-input', 'signature-agent'];

/**
 * Calls the cloud.
 *
 * @param {string} path the path after the API base
 * @param {object} [options] the fetch options
 * @returns {Promise<object|undefined>} the JSON answer, or undefined for an
 * error status or an answer that isn't JSON. Throws only when the cloud
 * can't be reached or doesn't answer in 2 seconds.
 */
async function cloud (path, options = {}) {
  const response = await fetch(CLOUD + path,
    { ...options, signal: AbortSignal.timeout(TIMEOUT_MS) });
  const text = await response.text();
  if (!response.ok) return undefined;
  try {
    return JSON.parse(text);
  } catch {
    return undefined;
  }
}

// The request headers the cloud uses, read on the first check and kept.
let headerNames;

/**
 * The names of the request headers the cloud uses. Only these are sent.
 *
 * @returns {Promise<Set<string>|undefined>} the names, or undefined when
 * the cloud gave no list
 */
async function cloudHeaders () {
  if (!headerNames) {
    const keys = await cloud('evidencekeys');
    if (!Array.isArray(keys)) return undefined;
    headerNames = new Set(keys
      .filter((key) => typeof key === 'string' && key.startsWith('header.'))
      .map((key) => key.slice(7).toLowerCase()));
  }
  return headerNames;
}

/**
 * The visitor's IP address, JA4 and HTTP/2 settings, as your server sees
 * them. Behind a load balancer or CDN, take the address from the header
 * yours sets instead.
 *
 * @param {import('http').IncomingMessage} req the request
 * @returns {{ip: string, ja4: string|null, h2: string|null}} what was seen
 */
function visitor (req) {
  return {
    // Node writes IPv4 addresses as ::ffff:a.b.c.d
    ip: req.socket.remoteAddress.replace(/^::ffff:/, ''),
    ja4: (JA4_HEADER && req.headers[JA4_HEADER]) || null,
    h2: (H2_HEADER && req.headers[H2_HEADER]) || null
  };
}

/**
 * Asks the cloud for the visitor's Human Confidence.
 *
 * @param {import('http').IncomingMessage} req the request
 * @returns {Promise<object>} the answer to keep in the session. Medium
 * when the cloud can't be reached or doesn't answer in time
 */
async function humanCheck (req) {
  const { ip, ja4, h2 } = visitor(req);
  let answer = 'Medium'; // for an error status or an answer that isn't JSON
  try {
    const headers = await cloudHeaders();
    if (headers) {
      const evidence = new URLSearchParams();
      for (const [name, value] of Object.entries(req.headers)) {
        if (headers.has(name)) evidence.set(name, value);
      }
      for (const name of DROPPED) evidence.delete(name);
      // Only your TLS terminator's values count, never ones the visitor
      // sends.
      evidence.delete('ja4');
      evidence.delete('h2');
      if (ja4) evidence.set('ja4', ja4);
      if (h2) evidence.set('h2', h2);
      // The License Key goes in the body, never the URL.
      evidence.set('license', LICENSE);
      evidence.set('values', VALUES);
      // The connection's address, never one the visitor sends, set last.
      evidence.delete('client-ip');
      evidence.set('client-ip', ip);
      // Larger than any browser sends. Never forwarded, treated as Medium.
      const json = evidence.toString().length <= MAX_BODY
        ? await cloud('json', { method: 'POST', body: evidence })
        : undefined;
      answer = json?.derived?.humanconfidence ?? 'Medium';
    }
  } catch (error) {
    // The cloud couldn't be reached in time, so the value is Medium.
    console.error('51Degrees:', error.message);
    answer = 'Medium';
  }
  if (answer === 'Low') console.log('Low:', ip, req.headers['user-agent']);
  return { answer, until: Date.now() + KEEP_MS, ip, ja4, h2 };
}

// Each session is kept on the server, under a random id in its cookie.
const sessions = new Map();

/**
 * The request's session, or a new one with a cookie set on the response.
 *
 * @param {import('http').IncomingMessage} req the request
 * @param {import('http').ServerResponse} res the response
 * @returns {object} the session
 */
function sessionOf (req, res) {
  const id = /(?:^|;\s*)sid=([0-9a-f]{64})/.exec(req.headers.cookie || '');
  if (id && sessions.has(id[1])) return sessions.get(id[1]);
  const fresh = randomBytes(32).toString('hex');
  const session = {};
  sessions.set(fresh, session);
  res.setHeader('Set-Cookie',
    `sid=${fresh}; Path=/; HttpOnly; SameSite=Lax`);
  return session;
}

/**
 * The session's answer, if it's still fresh and was given for this IP
 * address, JA4 and HTTP/2 settings. Otherwise undefined, and the session
 * counts as unchecked.
 *
 * @param {object} session the session
 * @param {import('http').IncomingMessage} req the request
 * @returns {object|undefined} the answer
 */
function checked (session, req) {
  const human = session.human;
  const { ip, ja4, h2 } = visitor(req);
  return human && human.until > Date.now() && human.ip === ip &&
    human.ja4 === ja4 && human.h2 === h2
    ? human
    : undefined;
}

/**
 * Sends an answer.
 *
 * @param {import('http').ServerResponse} res the response
 * @param {number} status the status code
 * @param {string} body the body
 * @param {object} [headers] more headers
 */
function send (res, status, body, headers = {}) {
  res.writeHead(status, { 'Content-Type': 'text/html; charset=utf-8', ...headers });
  res.end(body);
}

// Printed when the server starts, with links to follow up.
const FIND_OUT_MORE = [
  'Find out more:',
  '\tThe Pipeline API: https://github.com/51Degrees/51degrees-node/tree/main/pipeline',
  '\tThis gate, explained: https://51degrees.com/documentation/_services__cloud__human_confidence.html',
  '\tHuman Confidence quick start: https://51degrees.com/documentation/_human_confidence__quickstart.html',
  '\tContact us: https://51degrees.com/contact-us'
].join('\n');

const server = createServer(async (req, res) => {
  const session = sessionOf(req, res);
  const path = new URL(req.url, 'http://localhost').pathname;

  // Pages for people. Unchecked sessions are checked first.
  if (req.method === 'GET' && /^\/products\/[^/]+$/.test(path)) {
    let human = checked(session, req);
    if (!human) {
      human = await humanCheck(req);
      session.human = human;
    }
    if (human.answer === 'High') {
      return send(res, 200, 'Product page with prices');
    }
    return send(res, 302, '', {
      Location: human.answer === 'Low' ? '/automated-access' : '/challenge'
    });
  }

  // APIs answer only sessions the gate has let in.
  if (req.method === 'GET' && /^\/api\/prices\/[^/]+$/.test(path)) {
    if (checked(session, req)?.answer !== 'High') return send(res, 403, '');
    return send(res, 200, JSON.stringify({ price: 19.99 }),
      { 'Content-Type': 'application/json' });
  }
  if (req.method === 'GET' && path === '/challenge') {
    return send(res, 200, 'Your CAPTCHA, sign-in, or notice goes here.');
  }
  if (req.method === 'GET' && path === '/automated-access') {
    return send(res, 200, 'This page is for people. To use our prices in ' +
      'software, ask us about a data license.');
  }
  send(res, 404, 'Not found');
});

server.listen(PORT, () => {
  console.log(`Open http://localhost:${PORT}/products/1`);
  console.log(FIND_OUT_MORE);
});
```
@endsnippet
@startsnippet{python}
This needs Python 3.10 or later and the `requests` package. Save it as `humanconfidence_ja4_gate.py`, then run these two commands.

```bash
pip install requests
_51DEGREES_LICENSE_KEY=YOUR_LICENSE_KEY _51DEGREES_JA4_HEADER=x-ja4 _51DEGREES_H2_HEADER=x-h2 python humanconfidence_ja4_gate.py
```

```python
# A Human Confidence gate for a host whose TLS terminator or load balancer
# reports the visitor's JA4 and HTTP/2 settings, using only Python's
# standard library and requests. There is no holding page. The server sends
# what it measures to the cloud, and Human Confidence comes straight back.
# Run it, then open http://localhost:5151/products/1
#
#   _51DEGREES_LICENSE_KEY=... _51DEGREES_JA4_HEADER=x-ja4 \
#     _51DEGREES_H2_HEADER=x-h2 python humanconfidence_ja4_gate.py
#
# Environment variables:
#   _51DEGREES_LICENSE_KEY         stays on the server
#   _51DEGREES_JA4_HEADER          the request header holding the JA4
#   _51DEGREES_H2_HEADER           the request header holding the HTTP/2
#                                  settings
#   _51DEGREES_CLOUD_ENDPOINT      the API base, ending /api/v4/
#   _51DEGREES_EXAMPLE_HTTP_PORTS  the port, 5151 unless set
import os
import re
import secrets
import sys
import time
import urllib.parse
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

import requests

CLOUD = (os.environ.get("_51DEGREES_CLOUD_ENDPOINT") or
         "https://cloud.51degrees.com/api/v4/").rstrip("/") + "/"
LICENSE = os.environ.get("_51DEGREES_LICENSE_KEY", "")  # stays on the server
# The request headers your TLS terminator or load balancer puts the
# visitor's JA4 and HTTP/2 settings in. Without them the answer has no
# value.
JA4_HEADER = os.environ.get("_51DEGREES_JA4_HEADER", "").lower()
H2_HEADER = os.environ.get("_51DEGREES_H2_HEADER", "").lower()
PORT = int(
    (os.environ.get("_51DEGREES_EXAMPLE_HTTP_PORTS") or "5151").split(",")[0])
VALUES = "derived.humanconfidence,derived.humanconfidencesource"
KEEP_SECONDS = 30 * 60  # ask the cloud again after 30 minutes
TIMEOUT_SECONDS = 2  # a slow cloud can't hold up the website longer
MAX_BODY = 16384  # larger than any browser sends, never forwarded
# Headers on the cloud's list that a visitor can set to anything. They are
# never sent. protocol describes the connection, which only the server
# knows. Send the signature headers only if your server verifies Web Bot
# Auth.
DROPPED = ("protocol", "id.usage", "id.email", "id.salt",
           "signature", "signature-input", "signature-agent")


def cloud(path, body=None):
    """
    Calls the cloud, with a GET, or a POST of the form body when there is
    one. Returns the JSON answer, or None for an error status or an answer
    that isn't JSON. Raises requests.RequestException only when the cloud
    can't be reached or doesn't answer in 2 seconds.
    """
    if body is None:
        response = requests.get(CLOUD + path, timeout=TIMEOUT_SECONDS)
    else:
        response = requests.post(
            CLOUD + path, data=body, timeout=TIMEOUT_SECONDS,
            headers={"Content-Type": "application/x-www-form-urlencoded"})
    if not 200 <= response.status_code < 300:
        return None
    try:
        return response.json()
    except ValueError:
        return None


# The request headers the cloud uses, read on the first check and kept.
header_names = None


def cloud_headers():
    """
    The names of the request headers the cloud uses. Only these are sent.
    None when the cloud gave no list.
    """
    global header_names
    if header_names is None:
        keys = cloud("evidencekeys")
        if not isinstance(keys, list):
            return None
        header_names = {
            key[7:].lower() for key in keys
            if isinstance(key, str) and key.startswith("header.")}
    return header_names


def visitor(handler):
    """
    The visitor's IP address, JA4 and HTTP/2 settings, as your server sees
    them. Behind a load balancer or CDN, take the address from the header
    yours sets instead.
    """
    return (handler.client_address[0],
            (JA4_HEADER and handler.headers.get(JA4_HEADER)) or None,
            (H2_HEADER and handler.headers.get(H2_HEADER)) or None)


def human_check(handler):
    """
    Asks the cloud for the visitor's Human Confidence. Returns the answer
    to keep in the session. Medium when the cloud can't be reached or
    doesn't answer in time.
    """
    ip, ja4, h2 = visitor(handler)
    answer = "Medium"  # for an error status or an answer that isn't JSON
    try:
        headers = cloud_headers()
        if headers:
            evidence = {}
            for name, value in handler.headers.items():
                if name.lower() in headers:
                    evidence[name.lower()] = value
            for name in DROPPED:
                evidence.pop(name, None)
            # Only your TLS terminator's values count, never ones the
            # visitor sends.
            evidence.pop("ja4", None)
            evidence.pop("h2", None)
            if ja4:
                evidence["ja4"] = ja4
            if h2:
                evidence["h2"] = h2
            # The License Key goes in the body, never the URL.
            evidence["license"] = LICENSE
            evidence["values"] = VALUES
            evidence.pop("client-ip", None)
            evidence["client-ip"] = ip  # set last, so no header can replace it
            body = urllib.parse.urlencode(evidence)
            # Larger than any browser sends. Never forwarded, treated as
            # Medium.
            json = cloud("json", body) if len(body) <= MAX_BODY else None
            derived = json.get("derived") if isinstance(json, dict) else None
            if isinstance(derived, dict):
                answer = derived.get("humanconfidence") or "Medium"
    except requests.RequestException as error:
        # The cloud couldn't be reached in time, so the value is Medium.
        print("51Degrees:", type(error).__name__, file=sys.stderr,
              flush=True)
        answer = "Medium"
    if answer == "Low":
        print("Low:", ip, handler.headers.get("User-Agent"), flush=True)
    return {"answer": answer, "until": time.time() + KEEP_SECONDS,
            "ip": ip, "ja4": ja4, "h2": h2}


# Each session is kept on the server, under a random id in its cookie.
sessions = {}


def session_of(handler):
    """
    The request's session, or a new one with a cookie set on the response.
    """
    found = re.search(r"(?:^|;\s*)sid=([0-9a-f]{64})",
                      handler.headers.get("Cookie", ""))
    if found and found.group(1) in sessions:
        return sessions[found.group(1)]
    fresh = secrets.token_hex(32)
    session = sessions[fresh] = {}
    handler.cookie = f"sid={fresh}; Path=/; HttpOnly; SameSite=Lax"
    return session


def checked(session, handler):
    """
    The session's answer, if it's still fresh and was given for this IP
    address, JA4 and HTTP/2 settings. Otherwise None, and the session
    counts as unchecked.
    """
    human = session.get("human")
    if (human and human["until"] > time.time() and
            (human["ip"], human["ja4"], human["h2"]) == visitor(handler)):
        return human
    return None


def send(handler, status, body, headers=None):
    """Sends an answer."""
    data = body.encode()
    handler.send_response(status)
    headers = {"Content-Type": "text/html; charset=utf-8", **(headers or {})}
    if handler.cookie:
        headers["Set-Cookie"] = handler.cookie
    headers["Content-Length"] = str(len(data))
    for name, value in headers.items():
        handler.send_header(name, value)
    handler.end_headers()
    handler.wfile.write(data)


# Printed when the server starts, with links to follow up.
FIND_OUT_MORE = "\n".join([
    "Find out more:",
    "\tPipeline API for Python: "
    "https://github.com/51Degrees/51degrees-python/tree/main/pipeline",
    "\tThis gate, explained: "
    "https://51degrees.com/documentation/_services__cloud__human_confidence.html",
    "\tHuman Confidence quick start: "
    "https://51degrees.com/documentation/_human_confidence__quickstart.html",
    "\tContact us: "
    "https://51degrees.com/contact-us",
])


class Gate(BaseHTTPRequestHandler):

    def do_GET(self):
        self.answer()

    def log_message(self, format, *args):
        pass  # only the gate's own lines are printed

    def answer(self):
        self.cookie = None
        session = session_of(self)
        path = urllib.parse.urlsplit(self.path).path

        # Pages for people. Unchecked sessions are checked first.
        if re.fullmatch(r"/products/[^/]+", path):
            human = checked(session, self)
            if not human:
                human = human_check(self)
                session["human"] = human
            if human["answer"] == "High":
                return send(self, 200, "Product page with prices")
            return send(self, 302, "", {
                "Location": "/automated-access" if human["answer"] == "Low"
                else "/challenge"})

        # APIs answer only sessions the gate has let in.
        if re.fullmatch(r"/api/prices/[^/]+", path):
            human = checked(session, self)
            if not human or human["answer"] != "High":
                return send(self, 403, "")
            return send(self, 200, '{"price": 19.99}',
                        {"Content-Type": "application/json"})
        if path == "/challenge":
            return send(self, 200,
                        "Your CAPTCHA, sign-in, or notice goes here.")
        if path == "/automated-access":
            return send(self, 200, "This page is for people. To use our "
                        "prices in software, ask us about a data license.")
        send(self, 404, "Not found")


def main():
    server = ThreadingHTTPServer(("", PORT), Gate)
    print(f"Open http://localhost:{PORT}/products/1", flush=True)
    print(FIND_OUT_MORE, flush=True)
    server.serve_forever()


if __name__ == "__main__":
    main()
```
@endsnippet
@startsnippet{go}
This needs Go and no modules. Save it as `main.go` in an empty folder, then run it there with your License Key and the names of the two headers your TLS terminator sets.

```bash
_51DEGREES_LICENSE_KEY=YOUR_LICENSE_KEY _51DEGREES_JA4_HEADER=x-ja4 _51DEGREES_H2_HEADER=x-h2 go run main.go
```

```go
// A Human Confidence gate for a host whose TLS terminator or load balancer
// reports the visitor's JA4 and HTTP/2 settings, using only Go's standard
// library. There is no holding page. The server sends what it measures to
// the cloud, and Human Confidence comes straight back. Run it, then open
// http://localhost:5151/products/1
//
//	_51DEGREES_LICENSE_KEY=... _51DEGREES_JA4_HEADER=x-ja4 \
//	  _51DEGREES_H2_HEADER=x-h2 go run main.go
//
// Environment variables:
//
//	_51DEGREES_LICENSE_KEY         stays on the server
//	_51DEGREES_JA4_HEADER          the request header holding the JA4
//	_51DEGREES_H2_HEADER           the request header holding the HTTP/2
//	                               settings
//	_51DEGREES_CLOUD_ENDPOINT      the API base, ending /api/v4/
//	_51DEGREES_EXAMPLE_HTTP_PORTS  the port, 5151 unless set
package main

import (
	"crypto/rand"
	"encoding/hex"
	"encoding/json"
	"fmt"
	"io"
	"log"
	"net"
	"net/http"
	"net/url"
	"os"
	"regexp"
	"sort"
	"strings"
	"sync"
	"time"
)

var (
	endpoint = strings.TrimRight(env("_51DEGREES_CLOUD_ENDPOINT",
		"https://cloud.51degrees.com/api/v4/"), "/") + "/"
	licenseKey = os.Getenv("_51DEGREES_LICENSE_KEY") // stays on the server
	// The request headers your TLS terminator or load balancer puts the
	// visitor's JA4 and HTTP/2 settings in. Without them the answer has no
	// value.
	ja4Header = os.Getenv("_51DEGREES_JA4_HEADER")
	h2Header  = os.Getenv("_51DEGREES_H2_HEADER")
	port      = strings.TrimSpace(strings.Split(
		env("_51DEGREES_EXAMPLE_HTTP_PORTS", "5151"), ",")[0])
)

const (
	values  = "derived.humanconfidence,derived.humanconfidencesource"
	keepFor = 30 * time.Minute // ask the cloud again after 30 minutes
	timeout = 2 * time.Second  // a slow cloud can't hold up the website longer
	maxBody = 16384            // larger than any browser sends, never forwarded
)

// Headers on the cloud's list that a visitor can set to anything. They are
// never sent. protocol describes the connection, which only the server
// knows. Send the signature headers only if your server verifies Web Bot
// Auth.
var dropped = map[string]bool{"protocol": true, "id.usage": true,
	"id.email": true, "id.salt": true, "signature": true,
	"signature-input": true, "signature-agent": true}

// client calls the cloud. Its limit covers the whole call, answer included.
var client = &http.Client{Timeout: timeout}

// cloud calls the cloud, with a GET, or a POST of the form body when there
// is one. It returns the JSON answer, or nil for an error status or an
// answer that isn't JSON. It returns an error only when the cloud can't be
// reached or doesn't answer in 2 seconds.
func cloud(path, body string) (any, error) {
	var response *http.Response
	var err error
	if body == "" {
		response, err = client.Get(endpoint + path)
	} else {
		response, err = client.Post(endpoint+path,
			"application/x-www-form-urlencoded", strings.NewReader(body))
	}
	if err != nil {
		return nil, err
	}
	defer response.Body.Close()
	text, err := io.ReadAll(response.Body)
	if err != nil {
		return nil, err
	}
	if response.StatusCode < 200 || response.StatusCode > 299 {
		return nil, nil
	}
	var result any
	if json.Unmarshal(text, &result) != nil {
		return nil, nil
	}
	return result, nil
}

// The request headers the cloud uses, read on the first check and kept,
// guarded by mu.
var headerNames map[string]bool

// cloudHeaders returns the names of the request headers the cloud uses.
// Only these are sent. It returns nil when the cloud gave no list.
func cloudHeaders() (map[string]bool, error) {
	mu.Lock()
	names := headerNames
	mu.Unlock()
	if names == nil {
		keys, err := cloud("evidencekeys", "")
		list, ok := keys.([]any)
		if !ok {
			return nil, err
		}
		names = map[string]bool{}
		for _, key := range list {
			if name, ok := key.(string); ok && strings.HasPrefix(name, "header.") {
				names[strings.ToLower(name[7:])] = true
			}
		}
		mu.Lock()
		headerNames = names
		mu.Unlock()
	}
	return names, nil
}

// seen is the visitor's IP address, JA4 and HTTP/2 settings, as your server
// sees them. An empty value wasn't given.
type seen struct {
	ip, ja4, h2 string
}

// visitor returns what the server sees of the visitor. Behind a load
// balancer or CDN, take the address from the header yours sets instead.
func visitor(r *http.Request) seen {
	ip, _, _ := net.SplitHostPort(r.RemoteAddr)
	return seen{ip: ip, ja4: header(r, ja4Header), h2: header(r, h2Header)}
}

// header returns a request header's value, or empty when the name is.
func header(r *http.Request, name string) string {
	if name == "" {
		return ""
	}
	return r.Header.Get(name)
}

// humanCheck asks the cloud for the visitor's Human Confidence. It returns
// the answer to keep in the session. Medium when the cloud can't be reached
// or doesn't answer in time.
func humanCheck(r *http.Request) *human {
	v := visitor(r)
	answer := "Medium" // for an error status or an answer that isn't JSON
	headers, err := cloudHeaders()
	if headers != nil {
		var evidence []string
		add := func(name, value string) {
			evidence = append(evidence, url.QueryEscape(name)+"="+url.QueryEscape(value))
		}
		for name, value := range r.Header {
			name = strings.ToLower(name)
			// Only your TLS terminator's values count for ja4 and h2, and
			// the connection's address for client-ip, never ones the
			// visitor sends.
			if headers[name] && !dropped[name] && name != "ja4" &&
				name != "h2" && name != "client-ip" {
				add(name, strings.Join(value, ", "))
			}
		}
		sort.Strings(evidence)
		if v.ja4 != "" {
			add("ja4", v.ja4)
		}
		if v.h2 != "" {
			add("h2", v.h2)
		}
		// The License Key goes in the body, never the URL.
		add("license", licenseKey)
		add("values", values)
		add("client-ip", v.ip) // set last, from the connection
		body := strings.Join(evidence, "&")
		// Larger than any browser sends. Never forwarded, treated as Medium.
		var result any
		if len(body) <= maxBody {
			result, err = cloud("json", body)
		}
		object, _ := result.(map[string]any)
		derived, _ := object["derived"].(map[string]any)
		if value, ok := derived["humanconfidence"].(string); ok && value != "" {
			answer = value
		}
	}
	if err != nil {
		// The cloud couldn't be reached in time, so the value is Medium.
		fmt.Fprintln(os.Stderr, "51Degrees:", err)
		answer = "Medium"
	}
	if answer == "Low" {
		fmt.Println("Low:", v.ip, r.UserAgent())
	}
	return &human{answer: answer, until: time.Now().Add(keepFor), seen: v}
}

// session is what the server keeps for each session.
type session struct {
	human *human // the answer, once the session has been checked
}

// human is an answer, kept until a time, for the IP address, JA4 and HTTP/2
// settings it was given for.
type human struct {
	answer string
	until  time.Time
	seen   seen
}

// Each session is kept on the server, under a random id in its cookie. mu
// guards the sessions and what they hold.
var (
	mu       sync.Mutex
	sessions = map[string]*session{}
)

// randomHex returns 32 random bytes as hex.
func randomHex() string {
	b := make([]byte, 32)
	if _, err := rand.Read(b); err != nil {
		panic(err)
	}
	return hex.EncodeToString(b)
}

// sessionOf returns the request's session, or a new one with a cookie set on
// the response.
func sessionOf(w http.ResponseWriter, r *http.Request) *session {
	mu.Lock()
	defer mu.Unlock()
	if cookie, err := r.Cookie("sid"); err == nil && sessions[cookie.Value] != nil {
		return sessions[cookie.Value]
	}
	fresh := randomHex()
	s := &session{}
	sessions[fresh] = s
	http.SetCookie(w, &http.Cookie{Name: "sid", Value: fresh, Path: "/",
		HttpOnly: true, SameSite: http.SameSiteLaxMode})
	return s
}

// checked returns the session's answer, if it's still fresh and was given
// for this IP address, JA4 and HTTP/2 settings. Otherwise nil, and the
// session counts as unchecked.
func checked(s *session, r *http.Request) *human {
	mu.Lock()
	defer mu.Unlock()
	h := s.human
	if h != nil && time.Now().Before(h.until) && h.seen == visitor(r) {
		return h
	}
	return nil
}

// send sends an answer, with more headers as name and value pairs.
func send(w http.ResponseWriter, status int, body string, headers ...string) {
	w.Header().Set("Content-Type", "text/html; charset=utf-8")
	for i := 0; i+1 < len(headers); i += 2 {
		w.Header().Set(headers[i], headers[i+1])
	}
	w.WriteHeader(status)
	io.WriteString(w, body)
}

// env returns an environment variable, or a default when it's not set.
func env(name, fallback string) string {
	if value := os.Getenv(name); value != "" {
		return value
	}
	return fallback
}

// Printed when the server starts, with links to follow up.
const findOutMore = `Find out more:
	The Pipeline API: https://github.com/51Degrees/51degrees-go/tree/main/pipeline
	This gate, explained: https://51degrees.com/documentation/_services__cloud__human_confidence.html
	Human Confidence quick start: https://51degrees.com/documentation/_human_confidence__quickstart.html
	Contact us: https://51degrees.com/contact-us`

var (
	productPath = regexp.MustCompile(`^/products/[^/]+$`)
	pricePath   = regexp.MustCompile(`^/api/prices/[^/]+$`)
)

// handle answers one request.
func handle(w http.ResponseWriter, r *http.Request) {
	s := sessionOf(w, r)
	path := r.URL.Path

	// Pages for people. Unchecked sessions are checked first.
	if r.Method == http.MethodGet && productPath.MatchString(path) {
		h := checked(s, r)
		if h == nil {
			h = humanCheck(r)
			mu.Lock()
			s.human = h
			mu.Unlock()
		}
		if h.answer == "High" {
			send(w, http.StatusOK, "Product page with prices")
			return
		}
		location := "/challenge"
		if h.answer == "Low" {
			location = "/automated-access"
		}
		send(w, http.StatusFound, "", "Location", location)
		return
	}

	// APIs answer only sessions the gate has let in.
	if r.Method == http.MethodGet && pricePath.MatchString(path) {
		if h := checked(s, r); h == nil || h.answer != "High" {
			send(w, http.StatusForbidden, "")
			return
		}
		send(w, http.StatusOK, `{"price":19.99}`, "Content-Type", "application/json")
		return
	}
	if r.Method == http.MethodGet && path == "/challenge" {
		send(w, http.StatusOK, "Your CAPTCHA, sign-in, or notice goes here.")
		return
	}
	if r.Method == http.MethodGet && path == "/automated-access" {
		send(w, http.StatusOK, "This page is for people. To use our prices in "+
			"software, ask us about a data license.")
		return
	}
	send(w, http.StatusNotFound, "Not found")
}

func main() {
	listener, err := net.Listen("tcp", "localhost:"+port)
	if err != nil {
		log.Fatal(err)
	}
	fmt.Println("Open http://localhost:" + port + "/products/1")
	fmt.Println(findOutMore)
	server := &http.Server{
		Handler: http.HandlerFunc(handle),
		// A limit on reading the request headers, so a slow client can't
		// hold a connection open.
		ReadHeaderTimeout: 10 * time.Second,
	}
	log.Fatal(server.Serve(listener))
}
```
@endsnippet
@startsnippet{rust}
This needs Rust and five crates. Make a project, add the crates, put this in its `src/main.rs`, then run it with your License Key and the names of the two headers your TLS terminator sets.

```bash
cargo new human-confidence-ja4-gate
cd human-confidence-ja4-gate
cargo add axum@0.8 serde_json@1 getrandom@0.3
cargo add tokio@1 --features rt-multi-thread,macros,net
cargo add reqwest@0.13 --no-default-features --features rustls,form,json
_51DEGREES_LICENSE_KEY=YOUR_LICENSE_KEY _51DEGREES_JA4_HEADER=x-ja4 _51DEGREES_H2_HEADER=x-h2 cargo run
```

```rust
// A Human Confidence gate for a host whose TLS terminator or load balancer
// reports the visitor's JA4 and HTTP/2 settings, using axum, tokio and
// reqwest. There is no holding page. The server sends what it measures to
// the cloud, and Human Confidence comes straight back. Run it, then open
// http://localhost:5151/products/1
//
//   _51DEGREES_LICENSE_KEY=... _51DEGREES_JA4_HEADER=x-ja4 \
//     _51DEGREES_H2_HEADER=x-h2 cargo run
//
// Environment variables:
//   _51DEGREES_LICENSE_KEY         stays on the server
//   _51DEGREES_JA4_HEADER          the request header holding the JA4
//   _51DEGREES_H2_HEADER           the request header holding the HTTP/2
//                                  settings
//   _51DEGREES_CLOUD_ENDPOINT      the API base, ending /api/v4/
//   _51DEGREES_EXAMPLE_HTTP_PORTS  the port, 5151 unless set
use std::collections::{HashMap, HashSet};
use std::env;
use std::net::{IpAddr, SocketAddr};
use std::sync::{LazyLock, Mutex};
use std::time::{Duration, Instant};

use axum::extract::{ConnectInfo, Request};
use axum::http::header::{CONTENT_TYPE, LOCATION, SET_COOKIE};
use axum::http::{HeaderMap, HeaderName, HeaderValue, Method, StatusCode};
use axum::response::{IntoResponse, Response};
use axum::Router;
use serde_json::Value;

/// An environment variable, or the default when it's unset or empty.
fn setting(name: &str, default: &str) -> String {
    env::var(name)
        .ok()
        .filter(|value| !value.is_empty())
        .unwrap_or_else(|| default.to_owned())
}

static CLOUD: LazyLock<String> = LazyLock::new(|| {
    let base = setting(
        "_51DEGREES_CLOUD_ENDPOINT",
        "https://cloud.51degrees.com/api/v4/",
    );
    format!("{}/", base.trim_end_matches('/'))
});
// Stays on the server.
static LICENSE: LazyLock<String> = LazyLock::new(|| setting("_51DEGREES_LICENSE_KEY", ""));
// The request headers your TLS terminator or load balancer puts the
// visitor's JA4 and HTTP/2 settings in. Without them the answer has no
// value.
static JA4_HEADER: LazyLock<String> =
    LazyLock::new(|| setting("_51DEGREES_JA4_HEADER", "").to_lowercase());
static H2_HEADER: LazyLock<String> =
    LazyLock::new(|| setting("_51DEGREES_H2_HEADER", "").to_lowercase());
static PORT: LazyLock<u16> = LazyLock::new(|| {
    let ports = setting("_51DEGREES_EXAMPLE_HTTP_PORTS", "5151");
    ports
        .split(',')
        .next()
        .unwrap_or("")
        .trim()
        .parse()
        .unwrap_or(5151)
});
const VALUES: &str = "derived.humanconfidence,derived.humanconfidencesource";
// Ask the cloud again after 30 minutes.
const KEEP: Duration = Duration::from_secs(30 * 60);
// A slow cloud can't hold up the website longer.
const TIMEOUT: Duration = Duration::from_secs(2);
// Larger than any browser sends, never forwarded.
const MAX_BODY: usize = 16384;
// Headers on the cloud's list that a visitor can set to anything. They are
// never sent. protocol describes the connection, which only the server
// knows. Send the signature headers only if your server verifies Web Bot
// Auth.
const DROPPED: [&str; 7] = [
    "protocol",
    "id.usage",
    "id.email",
    "id.salt",
    "signature",
    "signature-input",
    "signature-agent",
];

// One client for every call to the cloud, each limited to 2 seconds in all.
static CLIENT: LazyLock<reqwest::Client> = LazyLock::new(|| {
    reqwest::Client::builder()
        .timeout(TIMEOUT)
        .build()
        .expect("the HTTP client starts")
});

/// Calls the cloud. Returns the JSON answer, or None for an error status or
/// an answer that isn't JSON. An error only when the cloud can't be reached
/// or doesn't answer in 2 seconds.
async fn cloud(request: reqwest::Request) -> Result<Option<Value>, reqwest::Error> {
    let response = CLIENT.execute(request).await?;
    let ok = response.status().is_success();
    let text = response.text().await?;
    if !ok {
        return Ok(None);
    }
    Ok(serde_json::from_str(&text).ok())
}

// The request headers the cloud uses, read on the first check and kept.
static HEADER_NAMES: Mutex<Option<HashSet<String>>> = Mutex::new(None);

/// The names of the request headers the cloud uses. Only these are sent.
/// None when the cloud gave no list.
async fn cloud_headers() -> Result<Option<HashSet<String>>, reqwest::Error> {
    if let Some(names) = HEADER_NAMES.lock().unwrap().clone() {
        return Ok(Some(names));
    }
    let request = CLIENT.get(format!("{}evidencekeys", *CLOUD)).build()?;
    let Some(Value::Array(keys)) = cloud(request).await? else {
        return Ok(None);
    };
    let names: HashSet<String> = keys
        .iter()
        .filter_map(Value::as_str)
        .filter_map(|key| key.strip_prefix("header."))
        .map(str::to_lowercase)
        .collect();
    *HEADER_NAMES.lock().unwrap() = Some(names.clone());
    Ok(Some(names))
}

/// The visitor's IP address, JA4 and HTTP/2 settings, as your server sees
/// them. Behind a load balancer or CDN, take the address from the header
/// yours sets instead.
#[derive(Clone, PartialEq)]
struct Visitor {
    ip: IpAddr,
    ja4: Option<String>,
    h2: Option<String>,
}

fn visitor(peer: SocketAddr, headers: &HeaderMap) -> Visitor {
    let measured = |name: &str| {
        let value = headers.get(name).filter(|_| !name.is_empty())?;
        let value = value.to_str().ok().filter(|value| !value.is_empty())?;
        Some(value.to_owned())
    };
    Visitor {
        // IPv4 addresses can arrive written as IPv6, ::ffff:a.b.c.d
        ip: peer.ip().to_canonical(),
        ja4: measured(&JA4_HEADER),
        h2: measured(&H2_HEADER),
    }
}

/// The answer a session was given, until when, and for which visitor.
#[derive(Clone)]
struct Human {
    answer: String,
    until: Instant,
    visitor: Visitor,
}

/// Asks the cloud for the visitor's Human Confidence. The answer to keep
/// in the session is Medium when the cloud can't be reached or doesn't
/// answer in time.
async fn human_check(visitor: Visitor, headers: &HeaderMap) -> Human {
    let checked = async {
        let Some(names) = cloud_headers().await? else {
            return Ok(None);
        };
        let mut evidence: Vec<(String, String)> = Vec::new();
        for name in headers.keys().map(HeaderName::as_str) {
            // Only your TLS terminator's values count, never ones the
            // visitor sends, and the address is the connection's.
            let kept = names.contains(name)
                && !DROPPED.contains(&name)
                && !["ja4", "h2", "client-ip"].contains(&name);
            if let Some(value) = headers.get(name).filter(|_| kept) {
                if let Ok(value) = value.to_str() {
                    evidence.push((name.to_owned(), value.to_owned()));
                }
            }
        }
        if let Some(ja4) = &visitor.ja4 {
            evidence.push(("ja4".to_owned(), ja4.clone()));
        }
        if let Some(h2) = &visitor.h2 {
            evidence.push(("h2".to_owned(), h2.clone()));
        }
        // The License Key goes in the body, never the URL.
        evidence.push(("license".to_owned(), LICENSE.clone()));
        evidence.push(("values".to_owned(), VALUES.to_owned()));
        // The connection's address, never one the visitor sends, set last.
        evidence.push(("client-ip".to_owned(), visitor.ip.to_string()));
        let request = CLIENT
            .post(format!("{}json", *CLOUD))
            .form(&evidence)
            .build()?;
        // Larger than any browser sends. Never forwarded, treated as Medium.
        let size = request.body().and_then(|body| body.as_bytes());
        if size.map_or(0, <[u8]>::len) > MAX_BODY {
            return Ok(None);
        }
        cloud(request).await
    };
    // Medium for an error status or an answer that isn't JSON.
    let answer = match checked.await {
        Ok(json) => json
            .as_ref()
            .and_then(|json| json["derived"]["humanconfidence"].as_str())
            .unwrap_or("Medium")
            .to_owned(),
        Err(error) => {
            // The cloud couldn't be reached in time, so the value is Medium.
            eprintln!("51Degrees: {error}");
            "Medium".to_owned()
        }
    };
    if answer == "Low" {
        println!("Low: {} {}", visitor.ip, user_agent_of(headers));
    }
    Human {
        answer,
        until: Instant::now() + KEEP,
        visitor,
    }
}

/// The visitor's User-Agent, for the log.
fn user_agent_of(headers: &HeaderMap) -> String {
    let value = headers
        .get("user-agent")
        .and_then(|value| value.to_str().ok());
    value.unwrap_or_default().to_owned()
}

// Each session is kept on the server, under a random id in its cookie.
static SESSIONS: LazyLock<Mutex<HashMap<String, Option<Human>>>> = LazyLock::new(Default::default);

/// The request's session id, and the cookie to set when it's a new one.
fn session_of(headers: &HeaderMap) -> (String, Option<String>) {
    let mut sessions = SESSIONS.lock().unwrap();
    let cookies = headers.get_all("cookie").iter();
    let id = cookies
        .filter_map(|value| value.to_str().ok())
        .flat_map(|value| value.split(';'))
        .filter_map(|pair| pair.trim().strip_prefix("sid="))
        .find(|id| id.len() == 64 && id.bytes().all(|b| b.is_ascii_hexdigit()));
    if let Some(id) = id.filter(|id| sessions.contains_key(*id)) {
        return (id.to_owned(), None);
    }
    let mut bytes = [0u8; 32];
    getrandom::fill(&mut bytes).expect("the system has a random source");
    let fresh: String = bytes.iter().map(|byte| format!("{byte:02x}")).collect();
    sessions.insert(fresh.clone(), None);
    let cookie = format!("sid={fresh}; Path=/; HttpOnly; SameSite=Lax");
    (fresh, Some(cookie))
}

/// The session's answer, if it's still fresh and was given for this IP
/// address, JA4 and HTTP/2 settings. Otherwise None, and the session
/// counts as unchecked.
fn checked(id: &str, visitor: &Visitor) -> Option<Human> {
    let sessions = SESSIONS.lock().unwrap();
    let human = sessions.get(id)?.clone()?;
    (human.until > Instant::now() && human.visitor == *visitor).then_some(human)
}

/// Sends an answer.
fn send(status: StatusCode, body: &str, headers: &[(HeaderName, &str)]) -> Response {
    let mut response = (status, body.to_owned()).into_response();
    let map = response.headers_mut();
    map.insert(
        CONTENT_TYPE,
        HeaderValue::from_static("text/html; charset=utf-8"),
    );
    for (name, value) in headers {
        if let Ok(value) = HeaderValue::from_str(value) {
            map.insert(name.clone(), value);
        }
    }
    response
}

/// True when the path is the prefix then one segment, as /products/1 is.
fn one_below(path: &str, prefix: &str) -> bool {
    path.strip_prefix(prefix)
        .is_some_and(|rest| !rest.is_empty() && !rest.contains('/'))
}

// Printed when the server starts, with links to follow up.
const FIND_OUT_MORE: &str = "Find out more:
\tThe Pipeline API: https://github.com/51Degrees/51degrees-rust/tree/main/pipeline-core
\tThis gate, explained: https://51degrees.com/documentation/_services__cloud__human_confidence.html
\tHuman Confidence quick start: https://51degrees.com/documentation/_human_confidence__quickstart.html
\tContact us: https://51degrees.com/contact-us";

/// Every request comes here, and leaves with the session's cookie when the
/// session is new.
async fn handle(ConnectInfo(peer): ConnectInfo<SocketAddr>, request: Request) -> Response {
    let (id, cookie) = session_of(request.headers());
    let mut response = answer(&id, peer, request).await;
    if let Some(cookie) = cookie.and_then(|cookie| HeaderValue::from_str(&cookie).ok()) {
        response.headers_mut().insert(SET_COOKIE, cookie);
    }
    response
}

/// The answer to a request, for the session with this id.
async fn answer(id: &str, peer: SocketAddr, request: Request) -> Response {
    let (parts, _) = request.into_parts();
    let (method, path, headers) = (&parts.method, parts.uri.path(), &parts.headers);
    let visitor = visitor(peer, headers);

    // Pages for people. Unchecked sessions are checked first.
    if method == Method::GET && one_below(path, "/products/") {
        let human = match checked(id, &visitor) {
            Some(human) => human,
            None => {
                let human = human_check(visitor, headers).await;
                SESSIONS
                    .lock()
                    .unwrap()
                    .insert(id.to_owned(), Some(human.clone()));
                human
            }
        };
        if human.answer == "High" {
            return send(StatusCode::OK, "Product page with prices", &[]);
        }
        let location = if human.answer == "Low" {
            "/automated-access"
        } else {
            "/challenge"
        };
        return send(StatusCode::FOUND, "", &[(LOCATION, location)]);
    }

    // APIs answer only sessions the gate has let in.
    if method == Method::GET && one_below(path, "/api/prices/") {
        if checked(id, &visitor).is_none_or(|human| human.answer != "High") {
            return send(StatusCode::FORBIDDEN, "", &[]);
        }
        let price = r#"{"price":19.99}"#;
        return send(StatusCode::OK, price, &[(CONTENT_TYPE, "application/json")]);
    }
    if method == Method::GET && path == "/challenge" {
        return send(
            StatusCode::OK,
            "Your CAPTCHA, sign-in, or notice goes here.",
            &[],
        );
    }
    if method == Method::GET && path == "/automated-access" {
        return send(
            StatusCode::OK,
            "This page is for people. To use our prices in software, ask us \
             about a data license.",
            &[],
        );
    }
    send(StatusCode::NOT_FOUND, "Not found", &[])
}

#[tokio::main]
async fn main() {
    let app = Router::new()
        .fallback(handle)
        .into_make_service_with_connect_info::<SocketAddr>();
    let listener = tokio::net::TcpListener::bind(("127.0.0.1", *PORT))
        .await
        .expect("the port is free");
    println!("Open http://localhost:{}/products/1", *PORT);
    println!("{FIND_OUT_MORE}");
    axum::serve(listener, app).await.expect("the server runs");
}
```
@endsnippet

# Test it

Start one of the step 1 servers with your keys and try the following. The addresses are the same whichever server you run.

1. Run `curl -i %http://localhost:5151/products/1`. You get the holding page back, with `Cache-Control: no-store`. Because curl doesn't run the script, nothing gets posted to `/human-check`.
2. Run `curl -i %http://localhost:5151/api/prices/1`. The response is `403 Forbidden`. curl didn't send a session cookie, so the session hasn't been checked.
3. Open %http://localhost:5151/products/1 in your browser. Your browser shows the holding page, and the holding page posts the sealed value and reloads. What you see next depends on the answer. With High you get the product page, with Medium the challenge, and with Low `/automated-access`.

On your own computer, the server from the section on JA4, HTTP/2 and the IP address has no TLS terminator to report the visitor's JA4 and HTTP/2 settings. The answer has no value, so every visitor ends up at the challenge. If you want to see High, Medium, and Low with that server, put it behind a TLS terminator or load balancer that reports them, and set `_51DEGREES_JA4_HEADER` and `_51DEGREES_H2_HEADER`.

# Find out more

- [Bots and humans](https://51degrees.com/bots-and-humans)
- [How likely is your traffic to be from real humans?](https://51degrees.com/blog/how-to-detect-bot-traffic-and-charge-ai), our post on what each answer means
- [Robots.txt generator](https://51degrees.com/robots-txt)
- [Human Confidence in the property dictionary](https://51degrees.com/developers/property-dictionary?item=Humans%20and%20bots%7CHuman%20Detection)
- @ref HumanConfidence_Analytics

Human Confidence needs the Pro plan, which you can [buy online](https://51degrees.com/referrer?url=https%3A%2F%2F51degrees-eu.chargifypay.com%2Fsubscribe%2Fsby5q4mtwdrd%2Fpro-monthly&conversion=SignUp), or the Bespoke plan for your own servers. Ask us about Bespoke through the [contact page](https://51degrees.com/contact-us).
