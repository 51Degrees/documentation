@page PipelineApi_WhatsNewV46 What's new in version 4.6

# What's new in version 4.6

Version 4.6 lets the cloud APIs redeem Human Confidence results, updates the 51Did clients, and makes the APIs behave more alike across languages. Some of these changes break code written for 4.5, so read @ref upgrading_from_45 "Upgrading from 4.5" before you update.

## Versions

| API | Version |
|---|---|
| .NET | 4.6.2 |
| Java | 4.6.2 |
| Node.js | 4.6.2 |
| PHP | 4.6.2 |
| Python | 4.6.2 |
| Go | 4.6.2 |
| Rust | 4.6.3. Version 4.6.2 of most crates was yanked from crates.io. The `fodid` and `fodid-client` crates stay at 4.6.2 |
| C/C++ | 4.6.4. It changes only documentation from 4.6.3 |
| NGINX | 4.6.2 |
| Varnish | 4.6.2 |

## Human Confidence {#human_confidence}

[Human Confidence](@ref HumanConfidence_Overview) rates how likely it is that a person is viewing the page. The browser always gets the answer sealed. Your server redeems it with the 51Degrees cloud to read the value.

- The Cloud Request Engine in .NET, Java, Node.js, PHP, Python, Go and Rust now redeems a sealed result for you. Pass the sealed result as the `query.humanconfidence` evidence, and the page your server issued as the `query.humanconfidencepage` evidence.
- `HumanConfidence` is now only ever `High`, `Medium` or `Low`. It's never `Unknown`. Where it can't be worked out, it has no value.
- Where a sealed result isn't redeemed, `HumanConfidence` is `Medium` and `HumanConfidenceSource` has no value.
- `HumanConfidenceSource` is a new property. It says how `HumanConfidence` was worked out. `Passive` means from the request alone. `Active` means the browser also ran the 51Degrees browser tests.
- `BrowserTestsJavaScript` is a new property. It holds the JavaScript that runs the browser tests on the page and sends the answers back with the next request. `HumanConfidenceSource` is `Active` once they're returned.
- .NET, Java, Node.js, PHP, Python and Rust add a Human Confidence client.
- Every language API has a new Human Confidence web example.

See [Deploy with the cloud](@ref Services_Cloud_HumanConfidence) for how to use it on your server.

## 51Did clients {#fodid_clients}

The [51Did](@ref Identifiers_51Did) clients now use the same names in every language.

- Redeem takes `sealedResult` and `transaction`, in the language's own case, in place of `result` and `challenge`.
- The redeem result has an outcome, or status, with its own type. The older context values, such as `Expired` and `Replayed`, still work but are deprecated.
- Java, Node.js, PHP, Python and Rust name the License Key option `licenseKey`, in the language's own case, in place of `licenceKey`. The old spelling still works but is deprecated.
- Every 51Did client adds a detailed verify call.

## Every API {#every_api}

These changes apply across the language APIs. Each one lists where it applies.

- **Environment variables.** Every API reads the names that start `_51DEGREES_`, such as `_51DEGREES_CLOUD_ENDPOINT` in place of `FOD_CLOUD_API_URL`. Node.js, PHP and Java still read some 4.5 names, with a warning, as do the NGINX make settings. .NET, Python, Go and Rust don't.
- **Thread safety.** In every language API, a Flow Data and its results aren't thread safe. If you share one across threads, you coordinate the reads and writes.
- **After processing.** In Java, Node.js, Python and Rust, adding to a Flow Data after it's processed fails. PHP and Go still allow it, with a warning.
- **Cloud timeout.** Cloud requests time out after two seconds by default in Java, Node.js, PHP and Python. Set `timeoutSeconds` (`setTimeOutSeconds` in Java, `timeout_seconds` in Python) if you need longer.
- **Usage sharing.** The usage sharing element runs last. In .NET, Java, Node.js and Go it's moved to the end for you, with a warning. In Python the builder raises an error. In Rust it must be last.
- **Response caching.** In .NET, Java, Node.js, Python and Rust, a response made for one visitor is never cached. With the Sequence Element, which web integrations add by default, the response cache answers no request, so expect more cloud requests. In Java, Node.js, PHP, Python and Rust, `51D_` values are part of the cache key.
- **Redirects.** Cloud requests in .NET, Java, Node.js, PHP and Go don't follow redirects, and neither do the .NET, Java, Node.js and PHP 51Did clients.
- **Location values.** Latitude and Longitude are rounded to three decimal places in .NET, Java, Node.js, PHP, C/C++, NGINX and Varnish.
- **Web examples.** The .NET, Java, Node.js, PHP, Python and Go web examples listen on port 5151.

## Upgrading from 4.5 {#upgrading_from_45}

### Steps for every API

1. Rename your environment variables to the `_51DEGREES_` names. For example, use `_51DEGREES_CLOUD_ENDPOINT` in place of `FOD_CLOUD_API_URL`.
2. If you redeem 51Dids, pass `sealedResult` and `transaction`, and read the outcome in place of the context values.
3. If your code checks for `Unknown` in `HumanConfidence`, check for no value instead.
4. Don't share a Flow Data between threads without your own locking, and don't add to it after processing.
5. If your cloud requests need more than two seconds, set the timeout.
6. Put the usage sharing element last.

### By language

| API | What to change |
|---|---|
| .NET | `FiftyOne.Did`, `FiftyOne.Pipeline.Web`, `FiftyOne.DeviceDetection.RobotsTxt` and `FiftyOne.DeviceDetection.RobotsTxt.Cloud` target .NET 10 and no longer have a .NET Standard build, so if you use them on .NET 8 or 9, move to .NET 10. The other packages keep their .NET Standard build. `FOD_CLOUD_API_URL` is ignored with no warning, so recompile code that set it through the old constant. Use `RedeemSealedResultAsync` in place of `RedeemAsync`, and `Constants.CLOUD_ENDPOINT_ENV_VAR` in place of `Constants.FOD_CLOUD_API_URL`. The MSBuild properties are `_51DEGREES_REFERENCES`, `_51DEGREES_BUILT_ON_CI` and `_51DEGREES_PIPELINE_CORE_VERSION`. Code written for 4.5 still compiles, and logs a warning where it would now fail |
| Java | `DidClient.Builder.licenceKey` is `licenseKey`, and `hasLicenceKey` is `hasLicenseKey`. `close()` no longer declares `throws Exception`. A missing cloud property throws `PropertyMissingException`. IP Intelligence on-premise defaults to the Balanced profile. The example modules aren't published. Client-side JSON is served only from `/51dpipeline/json`, so allow that path through any filter. A property with no value is `null` in the JSON |
| Node.js | The `DidClient` option `licenceKey` is `licenseKey`. Core throws `Error` objects in place of strings. A built Pipeline's lists are frozen, and `flowData.data` is a getter. `evidence.get` returns only evidence an element accepts. The JSON Builder needs a Sequence Element. On-premise defaults stay as they were in 4.5 |
| PHP | The IP Intelligence classes take the `FiftyOneDegreesIpi` prefix, for example `FiftyOneDegreesIpiEngineIpiSwig`, so rebuild the extension. Typed getters throw on a missing value. The Cloud Request Engine's data key is `cloud-response`. Hardware profiles are objects, not arrays. Pipeline builders fail on a refused cloud key. On-premise IP Intelligence no longer reads `header.x-forwarded-for`. There's no build for thread-safe PHP |
| Python | `licence_key` is `license_key`, `has_licence_key` is `has_license_key`, and `redeem` takes `sealed_result` and `transaction`. A built Pipeline can't be changed, and `FlowData.data` isn't a dict. The Cloud Request Engine's data key is `cloud-response`. Building the Cloud Request Engine calls the cloud, and a refused key raises `CloudRequestException` |
| Go | `device-detection` needs Go 1.22. Use `ReloadFromBytes` in place of `ReloadFromMemory`, and `ProcessData` in place of the IP Intelligence `Process` and `ProcessWithResults`. `requestengine.EnvCloudAPIURL` is deprecated in favor of `EnvCloudEndpoint` |
| Rust | Use 4.6.3. `FlowData` and `ElementData` aren't `Sync`. Don't share a byte store with an older release. In `fodid-client`, `redeem` takes `sealed_result` and `transaction`. Inside a parallel group, Device Detection and IP Intelligence data from before the group reads as no value |
| C/C++ | The CMake options and environment variables start `_51DEGREES_`, for example `_51DEGREES_DD_PATH` and `_51DEGREES_IPI_PATH`. Rebuild code that uses `fiftyoneDegreesHeader`, which has new fields |
| NGINX | IP Intelligence defaults to the `HIGH_PERFORMANCE` profile. Set `51D_performance_profile_ipi IN_MEMORY;` to keep the 4.5 profile. A client IP value that's a list gives `NoMatch`. The make and Docker settings use the `_51DEGREES_` names |
| Varnish | IP Intelligence defaults to the `HIGH_PERFORMANCE` profile. `set_resp_headers` works only in `vcl_deliver` and `vcl_synth`. `DEVICE_DETECTION_KEY` and `DEVICE_DETECTION_URL` are no longer read. IP Intelligence `match` gives `N/A` for a list of addresses. `start` with an unusable data file fails the VCL load |

Each language's release notes on GitHub list every change.
