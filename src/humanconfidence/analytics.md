@page HumanConfidence_Analytics Human and bot traffic in your analytics

Analytics tools count a visit once the tag fires. Most leave out crawlers that announce themselves and count everything else. An AI agent driving a real browser loads the page and runs the JavaScript like anyone else, so it's counted as a user, and a rise in visits may have nothing to do with people.

You can split that out yourself by sending Human Confidence and the crawler properties to your analytics as custom dimensions. Then you can filter any report by them. We record it this way for every visit to 51degrees.com.

**Get a License Key with Human Confidence:** [buy the Pro plan online](https://51degrees.com/referrer?url=https%3A%2F%2F51degrees-eu.chargifypay.com%2Fsubscribe%2Fsby5q4mtwdrd%2Fpro-monthly&conversion=SignUp) for the cloud service, or [talk to us](https://51degrees.com/contact-us) about the Bespoke plan to run it on your own servers in a Docker container. [Compare plans](https://51degrees.com/pricing).

# What to send

| Property | What it tells you | Example values | Custom dimension name |
| -------- | ----------------- | -------------- | --------------------- |
| HumanConfidence | How likely it is that a person is looking at the page. Your server sends this one (see below). | High, Medium, Low, or no value | `derived_humanconfidence` |
| IsCrawler | Whether the request says it's an automated process. | true, false | `device_iscrawler` |
| CrawlerName | Which crawler. | OpenAI GPTBot, NotCrawler | `device_crawlername` |
| CrawlerUsage | What the crawler uses your content for. | Train, Input, Index, Search, N/A | `device_crawlerusage` |
| IsArtificialIntelligence | Whether the crawler works for an AI purpose. | True, False, N/A | `device_isartificialintelligence` |

Each name is the engine, then the property, in lower case. The [51Degrees WordPress plugin](https://wordpress.org/plugins/51degrees-optimize-by-device-location/) uses the same names, so a WordPress site and a hand-coded one can share one set of dimensions. If you use the plugin, give it a Resource Key that doesn't have Human Confidence, because the plugin sends its values from the browser.

What your tool calls a custom dimension varies. Matomo calls it a custom dimension, Adobe Analytics uses an eVar or a prop, and Google Analytics 4 takes an event parameter that you register as a custom dimension.

# Get the values into the page

1. [Create a Resource Key from this link](https://51degrees.com/configure/AQRVdgJ-Hdo_5wU130g). It opens with the properties in the table, and the ones Human Confidence needs, already ticked. Add the License Key from your plan.
2. The key sits in your page where anyone can read it, so limit it to your own domains. Otherwise someone else could use it and spend your requests.
3. Add the 51Degrees script after your analytics tag and pick up the values when it finishes. As in the @ref HumanConfidence_Quickstart, your server puts its value for the session in the script address as `transaction`, in place of `SESSION_TRANSACTION`, and sends it with the redeem. Send that page with `Cache-Control: no-store`, and use each value once. The page sends the crawler values straight to your analytics. Human Confidence is sealed in the page, so the page passes it to your own server instead.

```html
<script src="https://cloud.51degrees.com/api/v4/RESOURCE_KEY.js?transaction=SESSION_TRANSACTION"></script>
<script>
  var fodSent = false;
  fod.complete(function (data) {
    // Send once, even if the values are refreshed later.
    if (fodSent) return;
    fodSent = true;
    // Human Confidence is sealed in the page. Your server redeems it.
    fetch('/human-check', {
      method: 'POST',
      body: new URLSearchParams({ humanconfidence: data.derived.humanconfidence })
    });
    var values = {
      device_iscrawler: String(data.device.iscrawler),
      device_crawlername: data.device.crawlername,
      // A list for most crawlers, sent as one comma-separated value.
      device_crawlerusage: String(data.device.crawlerusage),
      device_isartificialintelligence: String(data.device.isartificialintelligence)
    };
    // Pass values to your analytics tool here.
  });
</script>
```

4. Hand `values` to whatever call your tool uses for custom dimensions or event properties. For GA4 that's one `gtag` event, and @ref Integrations_GoogleAnalytics walks through it.
5. Redeem the sealed value on your server. Step 4 of the @ref HumanConfidence_Quickstart shows how. Then send the High, Medium, or Low you get back to your analytics tool as `derived_humanconfidence`. Send it from the server, through the tool's own server-side collection. So that the value joins the visit your tag recorded, have the page send its analytics ID with the sealed value, the `client_id` for GA4 or the visitor ID for Matomo, and have the server send both.

   Here's the redeem in each language, from that language's Human Confidence gate example. The names in capitals, such as the License Key and the cloud's address, are set at the top of the example, which @ref Services_Cloud_HumanConfidence shows in full.

@startsnippets
@showsnippet{dotnet,C#}
@showsnippet{java,Java}
@showsnippet{php,PHP}
@showsnippet{node,Node.js}
@showsnippet{python,Python}
@showsnippet{go,Go}
@showsnippet{rust,Rust}
@defaultsnippet{Choose a language to see the redeem code.}
@startsnippet{dotnet}
```cs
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
```

The `FiftyOne.Did` package also has a `HumanConfidenceClient` class that makes this call, and the `FiftyOne.Pipeline.CloudRequestEngine` package redeems a sealed value passed as `query.humanconfidence` evidence in a pipeline.
@endsnippet
@startsnippet{java}
```java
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
```

The `pipeline.did` package also has a `HumanConfidenceClient` class that makes this call, and the `pipeline.cloudrequestengine` package redeems a sealed value passed as `query.humanconfidence` evidence in a pipeline.
@endsnippet
@startsnippet{php}
```php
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
```

The `51degrees/fiftyone.pipeline.did` package also has a `HumanConfidenceClient` class that makes this call, and the `51degrees/fiftyone.pipeline.cloudrequestengine` package redeems a sealed value passed as `query.humanconfidence` evidence in a pipeline.
@endsnippet
@startsnippet{node}
```js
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
```

The `fiftyone.pipeline.did` package also has a `HumanConfidenceClient` class that makes this call, and the `fiftyone.pipeline.cloudrequestengine` package redeems a sealed value passed as `query.humanconfidence` evidence in a pipeline.
@endsnippet
@startsnippet{python}
```python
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
```

The `fiftyone_pipeline_did` package also has a `HumanConfidenceClient` class that makes this call, and the `fiftyone_pipeline_cloudrequestengine` package redeems a sealed value passed as `query.humanconfidence` evidence in a pipeline.
@endsnippet
@startsnippet{go}
```go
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
```

The cloud request engine in `github.com/51Degrees/51degrees-go/pipeline/v4/cloud` also redeems a sealed value passed as `query.humanconfidence` evidence in a pipeline. Go has no `HumanConfidenceClient` class yet.
@endsnippet
@startsnippet{rust}
```rust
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
```

The `fodid-client` crate also has a `HumanConfidenceClient` that makes this call, and the `fiftyone-cloud-request-engine` crate redeems a sealed value passed as `query.humanconfidence` evidence in a pipeline.
@endsnippet

   For GA4, here's the send, from the same examples. It sends `derived_humanconfidence` on the page's `fod` event with the client ID and session ID the page sent, through Google's Measurement Protocol. @ref Integrations_GoogleAnalytics has the page's code and the settings it needs.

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
```cs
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
```
@endsnippet
@startsnippet{java}
```java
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
```
@endsnippet
@startsnippet{php}
```php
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
```
@endsnippet
@startsnippet{node}
```js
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
```
@endsnippet
@startsnippet{python}
```python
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
```
@endsnippet
@startsnippet{go}
```go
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
```
@endsnippet
@startsnippet{rust}
```rust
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
```
@endsnippet

# What to look at

Put Human Confidence next to the reports you already read.

- Chart High, Medium, and Low by month.
- Use CrawlerName, CrawlerUsage, and IsArtificialIntelligence to see which crawlers read which pages, and whether they index, train, or answer questions with them. Then set your robots.txt rules from what you see.

![Monthly visits by Human Confidence on a demonstration site, May to September, with known crawlers removed](images/human-confidence-analytics.svg)

This chart comes from a demonstration site, with known crawlers removed. From July, Low and Medium grew and High fell.

# Crawlers that never run the page

Plenty of crawlers don't run JavaScript. They never reach your tag, so your analytics never counts them. IsCrawler picks up the ones that do run it. You can keep them in, to see which AI crawlers read your pages, or send the values only when `device.iscrawler` is false. Either way, an agent that hides what it is still gets counted. Filter on Human Confidence to separate the visits most likely to be people from the rest.

# Find out more

- @ref Integrations_GoogleAnalytics, to send Human Confidence and the other 51Degrees properties to your GA4 reports
- @ref Services_Cloud_HumanConfidence, to act on the value on your server
- @ref PipelineApi_Features_ClientSideEvidence, for how the 51Degrees script works in the browser
- [Human Confidence in the property dictionary](https://51degrees.com/developers/property-dictionary?item=Humans%20and%20bots%7CHuman%20Detection)

Human Confidence needs the Pro plan, which you can [buy online](https://51degrees.com/referrer?url=https%3A%2F%2F51degrees-eu.chargifypay.com%2Fsubscribe%2Fsby5q4mtwdrd%2Fpro-monthly&conversion=SignUp), or the Bespoke plan for your own servers. Ask us about Bespoke through the [contact page](https://51degrees.com/contact-us).
