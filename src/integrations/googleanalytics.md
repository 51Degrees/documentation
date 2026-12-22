@page Integrations_GoogleAnalytics Google Analytics 4 (GA4)

Send 51Degrees properties to Google Analytics 4 as custom dimensions, and you can break down any GA4 report by them. You can see the device, what it cost when it came out and how old it is, the browser and operating system, the country and region of the visitor's IP address, whether the visit is a crawler, and Human Confidence, which says how confident 51Degrees is that a person is viewing the page.

Google Analytics 4 already filters some bot traffic. Google says GA4 automatically excludes "traffic from known bots and spiders", identified "using a combination of Google research and the International Spiders and Bots List, maintained by the Interactive Advertising Bureau" ([Google Analytics Help, known bot-traffic exclusion](https://support.google.com/analytics/answer/9888366), and the [IAB/ABC International Spiders and Bots List](https://www.iab.com/guidelines/iab-abc-international-spiders-bots-list/)). You can't turn that off, and GA4 won't tell you how much it excluded. Everything else is counted as users, including AI agents driving a real browser, because they load the page and fire the tag just as a person's browser would. The crawler properties and Human Confidence let you look at that traffic yourself.

For other analytics tools, see @ref HumanConfidence_Analytics.

# The properties

Pick the ones you want. Each is sent as an event parameter named after the element and the property, in lower case. The plan is the lowest one that includes the property, and every higher plan includes it too. [Compare plans](https://51degrees.com/pricing).

| Parameter | Property | What it holds | Plan |
| --- | --- | --- | --- |
| `device_devicetype` | DeviceType | The type of device, such as Desktop, SmartPhone or Tablet | Free |
| `device_iscrawler` | IsCrawler | True when the traffic identifies itself as a crawler | Free |
| `device_crawlername` | CrawlerName | The crawler's name, or NotCrawler | Free |
| `device_crawlerusage` | CrawlerUsage | What the crawler reads content for, such as search, AI indexing, AI model training or archiving, sent as one comma-separated value | Free |
| `device_hardwarevendor` | HardwareVendor | The company that makes the device or mainly sells it, such as Samsung | Essentials |
| `device_hardwarename` | HardwareName | The device's marketing names, such as Xperia Z5 | Essentials |
| `device_releaseage` | ReleaseAge | The age of the device in months since it was released | Essentials |
| `device_browsername` | BrowserName | The name of the browser | Essentials |
| `device_platformname` | PlatformName | The name of the operating system | Essentials |
| `device_isartificialintelligence` | IsArtificialIntelligence | True when the crawler works for an AI purpose, going by its CrawlerUsage | Essentials |
| `device_priceband` | PriceBand | The device's recommended retail price when it was released, as a range in US dollars | Pro |
| `derived_humanconfidence` | HumanConfidence | How confident 51Degrees is that a person is viewing the page, High, Medium or Low, or no value. Your server sends this one (see below) | Pro |
| `ip_countrycode` | CountryCode | The 2-character ISO 3166-1 code of the country the IP address is in | Pro |
| `ip_state` | State | The top-level subdivision, such as a US state or a UK country | Pro |
| `ip_region` | Region | The subdivision one level below State | Pro |

The last three come from @ref IpIntelligence_Overview, which looks up the visitor's IP address, so the visitor is never asked to share their location.

# Step 1. Create a Resource Key

[Create a Resource Key from this link](https://51degrees.com/configure/AQRVdgJ-Hdo_5wU130g). It opens with Human Confidence, the properties Human Confidence needs, and the crawler properties already ticked. Tick the other properties you want from the table, untick Human Confidence if your plan doesn't include it, and add the License Key from your plan.

Select only the properties you will send. HardwareName, PriceBand, and ReleaseAge depend on the detected model. For some devices, including iPhones, the client script gathers additional evidence before sending the event.

The key sits in your page where anyone can read it, so limit it to your own domains, otherwise someone else could spend your requests.

# Step 2. Send the page's event to GA4

Add the 51Degrees script below your Google tag (gtag.js), with your Resource Key in place of `RESOURCE_KEY` and your GA4 measurement ID in place of `MEASUREMENT_ID`. Your server makes a random value for each visitor's session, keeps it in the session, and puts it in the script address in place of `SESSION_TRANSACTION`, as step 3 of the @ref HumanConfidence_Quickstart says. When the script finishes, `fod.complete` passes the values to your function, and the function sends them to GA4 as one event called `fod`. A property that isn't on your key is left out of the event. Human Confidence is the exception. The page only has it sealed, so the function sends the sealed value to your server instead, with the visit's GA4 client ID and session ID, and step 3 sends it on to GA4.

```html
<script src="https://cloud.51degrees.com/api/v4/RESOURCE_KEY.js?transaction=SESSION_TRANSACTION"></script>
<script>
  var fodSent = false;
  fod.complete(function (data) {
    // Send once, even if the values are refreshed later.
    if (fodSent) return;
    fodSent = true;
    var params = {};
    // Adds a value when the key includes the property. A list, such as
    // HardwareName or CrawlerUsage, becomes one comma-separated value.
    function add(element, property) {
      var values = data[element];
      if (values && values[property] !== undefined && values[property] !== null) {
        params[element + '_' + property] = String(values[property]);
      }
    }
    ['devicetype', 'iscrawler', 'crawlername', 'crawlerusage',
     'hardwarevendor', 'hardwarename', 'releaseage', 'browsername',
     'platformname', 'isartificialintelligence', 'priceband']
      .forEach(function (property) { add('device', property); });
    ['countrycode', 'state', 'region']
      .forEach(function (property) { add('ip', property); });
    gtag('event', 'fod', params);
    // Human Confidence is sealed here. Send it to your server with this
    // visit's GA4 client ID and session ID, and the server sends the level
    // to GA4 on the same event.
    if (data.derived && data.derived.humanconfidence) {
      gtag('get', 'MEASUREMENT_ID', 'client_id', function (clientId) {
        gtag('get', 'MEASUREMENT_ID', 'session_id', function (sessionId) {
          fetch('/human-check', {
            method: 'POST',
            body: new URLSearchParams({
              humanconfidence: data.derived.humanconfidence,
              ga_client_id: clientId || '',
              ga_session_id: sessionId || ''
            })
          });
        });
      });
    }
  });
</script>
```

The event doesn't include a page view.

You won't find Human Confidence in this event. The page only ever has it as a sealed value, which the page passes to your own server. Your server redeems the sealed value and sends `derived_humanconfidence` to GA4. @ref HumanConfidence_Analytics takes you through the steps.

While testing, add `debug_mode: true` to the event parameters and watch for `fod` in DebugView (Admin, then Data display). Take it out before you go live.

# Step 3. Send Human Confidence from your server

Your server redeems the sealed value, as step 4 of the @ref HumanConfidence_Quickstart shows, and then sends the level to GA4 through Google's [Measurement Protocol](https://developers.google.com/analytics/devguides/collection/protocol/ga4). It sends `derived_humanconfidence` on the same `fod` event, with the client ID and session ID the page sent, so GA4 joins it to the visit. A cloud that can't be reached gives Medium, and Medium is sent too.

The send needs a Measurement Protocol API secret. Create one in GA4 under Admin, then Data streams, then your web stream, then Measurement Protocol API secrets. Google says the API secret is private, so keep it on your server and never put it in a page. The examples read the measurement ID and the secret from the `_51DEGREES_GA4_MEASUREMENT_ID` and `_51DEGREES_GA4_API_SECRET` environment variables, and send nothing unless both are set and the page sent a client ID.

Here's the send in each language, from that language's Human Confidence gate example, which @ref Services_Cloud_HumanConfidence shows in full. The names in capitals are set at the top of the example.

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

To test it, point the send at Google's validation server, `https://www.google-analytics.com/debug/mp/collect`, with the `_51DEGREES_GA4_ENDPOINT` environment variable. It collects nothing, and answers with what's wrong with the event. An empty `validationMessages` list means it found nothing wrong. The examples log that answer.

# Step 4. Register the custom dimensions

In GA4, go to Admin, then Data display, then Custom definitions. Create a custom dimension for each parameter you send, with Event scope and the parameter name exactly as it is in the table, for example `device_priceband`.

A standard GA4 property allows 50 event-scoped custom dimensions. Expect the values in reports 24 to 48 hours after the first events.

# Step 5. Build the reports

Add any of the custom dimensions as a secondary dimension on a report, or build an exploration around them. Some places to start:

- Conversion rate by price band or by device age, to see whether people on newer or more expensive devices behave differently.
- Engagement by country and region, from the visitor's IP address.
- Crawlers by name and usage, page by page, to see which ones read what.
- Count the Human Confidence events your server sends by High, Medium, and Low, and watch how the mix changes month to month. There are more ideas in @ref HumanConfidence_Analytics.

# WordPress

You don't need the code on WordPress. The free [51Degrees WordPress plugin](https://wordpress.org/plugins/51degrees-optimize-by-device-location/) connects to GA4 from its Google Analytics tab and tracks the properties on your Resource Key as custom dimensions. The plugin sends them from the browser, so the key you give it shouldn't include Human Confidence. For that connection the key has to be limited to your domains. The steps are in @ref DeviceDetection_OtherIntegrations_Wordpress.

# Find out more

- [The property dictionary](https://51degrees.com/developers/property-dictionary), for every property and the plan it needs
- @ref HumanConfidence_Analytics, for any analytics tool
- @ref IpIntelligence_Overview, for the country, state and region of an IP address
- @ref Services_Cloud_HumanConfidence, to act on Human Confidence on your server

[Compare plans](https://51degrees.com/pricing). The Pro plan, which includes Human Confidence, can be [bought online](https://51degrees.com/referrer?url=https%3A%2F%2F51degrees-eu.chargifypay.com%2Fsubscribe%2Fsby5q4mtwdrd%2Fpro-monthly&conversion=SignUp). Ask us about the Bespoke plan, which adds every property and on-premise use, through the [contact page](https://51degrees.com/contact-us).
