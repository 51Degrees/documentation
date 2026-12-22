@page HumanConfidence_Quickstart Human Confidence quick start

# Getting started with Human Confidence

Human Confidence comes from the 51Degrees cloud service. It isn't in the on-premise data files.

**Get a License Key with Human Confidence:** [buy the Pro plan online](https://51degrees.com/referrer?url=https%3A%2F%2F51degrees-eu.chargifypay.com%2Fsubscribe%2Fsby5q4mtwdrd%2Fpro-monthly&conversion=SignUp) for the cloud service, or [talk to us](https://51degrees.com/contact-us) about the Bespoke plan to run it on your own servers in a Docker container. [Compare plans](https://51degrees.com/pricing).

## Choose your integration

### Analytics
**Best for:** Finding out how much of your traffic is people before you change anything

**Benefits:**
- **No change for visitors** - People get every page just as they did before, while your server records the value
- **Any analytics tool** - GA4, Matomo, Adobe Analytics or anything else that takes custom dimensions

**Things to consider:**
- **Reports only** - Visitors aren't stopped or challenged
- **A server step** - The browser only ever holds a sealed value, so your server has to redeem it and send Human Confidence on to your analytics
- **JavaScript only** - Crawlers that don't run JavaScript don't fire your tag either

**How the value gets to your analytics:**
1. The 51Degrees script runs on your page and gets Human Confidence as a sealed value, which the page can't read.
2. Your page posts that sealed value to your own server.
3. Your server uses its License Key to redeem the sealed value and gets back High, Medium, or Low. The code is in steps 3 and 4 of the quick start below.
4. It's your server that sends the answer to your analytics tool, and nothing about Human Confidence goes from the browser.

**Guide:** @ref HumanConfidence_Analytics, with @ref Integrations_GoogleAnalytics for GA4

---

### Server
**Best for:** Deciding what each visit gets, for example a product page, an article, a listing, a form, or an API

**Benefits:**
- **Server-side decision** - Your server takes the sealed value from the page, redeems it with its License Key, and makes the decision
- **No SDK needed** - Use the single-file examples in C#, Java, PHP, Node.js, Python, Go, and Rust to call the cloud over HTTPS

**Things to consider:**
- **Holding page** - A visitor you haven't checked yet waits a moment on a holding page while the script runs
- **Network dependency** - Your server redeems the value once, then caches the answer for 30 minutes. When the cloud can't be reached, or takes more than 2 seconds, the examples count the visitor as Medium. So does an error answer from the cloud

**Guide:** @ref Services_Cloud_HumanConfidence

---

## Quick start

1. [Create a Resource Key from this link](https://51degrees.com/configure/AQRVdgJ-fPDE5gU130g). It opens with the properties Human Confidence needs already ticked. Add the License Key from your plan and create the key.
2. Open `%https://cloud.51degrees.com/api/v4/YOUR_RESOURCE_KEY.json` in a browser to check the key. Don't expect High, Medium, or Low in `derived.humanconfidence`. It holds a sealed string that the browser can't read.
3. Add the script to a page, with your Resource Key in place of `YOUR_RESOURCE_KEY`. Your server makes a random value for each visitor's session, keeps it in the session, and puts it in the script address as `transaction`, in place of `SESSION_TRANSACTION`. Send that page with `Cache-Control: no-store`, so no cache gives one visitor's value to another, and take the value out of the session when you redeem, so it's used once. When the script finishes, the page sends the sealed value to your own server.
   ```html
   <script src="https://cloud.51degrees.com/api/v4/YOUR_RESOURCE_KEY.js?transaction=SESSION_TRANSACTION"></script>
   <script>
     var fodSent = false;
     fod.complete(function (data) {
       // Send once, even if the values are refreshed later.
       if (fodSent) return;
       fodSent = true;
       // The page only holds a sealed value. Send it to your own server.
       fetch('/human-check', {
         method: 'POST',
         body: new URLSearchParams({ humanconfidence: data.derived.humanconfidence })
       });
     });
   </script>
   ```
4. On your server, redeem the sealed value straight away. Post it as `sealedResult` to `%https://cloud.51degrees.com/api/v4/hc/redeem`, and send your License Key either in the `X-51D-License-Key` header or as the `license` form field. Send the session's value as `transaction` too. A sealed value made for another session doesn't redeem with it. Keep the License Key on your server and never put it in a page. The answer is JSON. Its `humanConfidence` is High, Medium, or Low, and its `status` is `success` when the value was redeemed. Any other `status` means the value wasn't redeemed, so treat the answer as Medium. The other values are `expired`, `replayed`, `unreadable`, and `unconfirmed`, which comes with a 503. You can redeem a sealed value once, and only within 10 seconds of it being made. Your server can then act on the value or send it to your analytics.

   Here's the call in each language, from that language's Human Confidence gate example. It never sends an empty value, one over 16384 bytes, or one from a session with no transaction, and each of those counts as Medium. So does an answer that doesn't come within 2 seconds. The names in capitals, such as the License Key and the cloud's address, are set at the top of the example, which @ref Services_Cloud_HumanConfidence shows in full.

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

---

## Find out more

- @ref HumanConfidence_Overview
- @ref Services_Cloud_ResourceKeys
- @ref PipelineApi_Features_ClientSideEvidence, for how the 51Degrees script works in the browser
- [Human Confidence in the property dictionary](https://51degrees.com/developers/property-dictionary?item=Humans%20and%20bots%7CHuman%20Detection)

Human Confidence needs the Pro plan, which you can [buy online](https://51degrees.com/referrer?url=https%3A%2F%2F51degrees-eu.chargifypay.com%2Fsubscribe%2Fsby5q4mtwdrd%2Fpro-monthly&conversion=SignUp), or the Bespoke plan for your own servers. Ask us about Bespoke through the [contact page](https://51degrees.com/contact-us).
