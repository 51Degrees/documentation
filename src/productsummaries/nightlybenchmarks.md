@page ProductSummaries_Benchmarks_Nightly Nightly benchmarks

| API / Product | <center>Device Detection</center>                                                                                                                        | <center>IP Intelligence</center>                                                                                                                        |
|---------------|----------------------------------------------------------------------------------------------------------------------------------------------------------|---------------------------------------------------------------------------------------------------------------------------------------------------------|
| C/C++         | ![dd-cxx](https://raw.githubusercontent.com/51Degrees/51degrees-cxx/gh-images/perf-graph-Ubuntu_x64_Release-DetectionsPerSecond-latest.png)       | ![ip-cxx](https://raw.githubusercontent.com/51Degrees/51degrees-cxx/gh-images/perf-graph-Ubuntu_x64_Release-LookupsPerSecond-latest.png)          |
| .NET          | ![dd-dotnet](https://raw.githubusercontent.com/51Degrees/51degrees-dotnet/gh-images/perf-graph-Ubuntu_x64_Release-DetectionsPerSecond-latest.png) | ![ip-dotnet](https://raw.githubusercontent.com/51Degrees/51degrees-dotnet/gh-images/perf-graph-Ubuntu_x64_Release-LookupsPerSecond-latest.png) |
| Java          | ![dd-java](https://raw.githubusercontent.com/51Degrees/51degrees-java/gh-images/perf-graph-Ubuntu_Java_21-DeviceDetection_DetectionsPerSecond-latest.png)         | ![ip-java](https://raw.githubusercontent.com/51Degrees/51degrees-java/gh-images/perf-graph-Ubuntu_Java_21-IpIntelligence_DetectionsPerSecond-latest.png)         |
| Go            | ![dd-go](https://raw.githubusercontent.com/51Degrees/51degrees-go/gh-images/perf-graph-Ubuntu_Go_1.24-DetectionsPerSecond-latest.png)                     | ![ip-go](https://raw.githubusercontent.com/51Degrees/51degrees-go/gh-images/perf-graph-Ubuntu_Go_1.24-LookupsPerSecond-latest.png)      |
| Node.js       | ![dd-node](https://raw.githubusercontent.com/51Degrees/51degrees-node/gh-images/perf-graph-Ubuntu_Node_26-DetectionsPerSecond-latest.png)         | ![ip-node](https://raw.githubusercontent.com/51Degrees/51degrees-node/gh-images/perf-graph-Ubuntu_Node_26-LookupsPerSecond-latest.png)          |
| Python        | ![dd-python](https://raw.githubusercontent.com/51Degrees/51degrees-python/gh-images/perf-graph-Ubuntu_Python_3.14t-DetectionsPerSecond-latest.png)        | ![ip-python](https://raw.githubusercontent.com/51Degrees/51degrees-python/gh-images/perf-graph-Ubuntu_Python_3.14t-IpIntelligence_DetectionsPerSecond-latest.png) |
| PHP           | ![dd-php](https://raw.githubusercontent.com/51Degrees/51degrees-php/gh-images/perf-graph-Ubuntu_PHP_8.5-DetectionsPerSecond-latest.png)                  | ![ip-php](https://raw.githubusercontent.com/51Degrees/51degrees-php/gh-images/perf-graph-Ubuntu_PHP_8.5-LookupsPerSecond-latest.png)          |
| Rust          | ![dd-rust](https://raw.githubusercontent.com/51Degrees/51degrees-rust/gh-images/perf-graph-Ubuntu_24.04-DeviceDetection_DetectionsPerSecond-latest.png)               | ![ip-rust](https://raw.githubusercontent.com/51Degrees/51degrees-rust/gh-images/perf-graph-Ubuntu_24.04-IpIntelligence_LookupsPerSecond-latest.png)                  |
| NGINX         | ![dd-nginx](https://raw.githubusercontent.com/51Degrees/51degrees-nginx/gh-images/perf-graph-ubuntu-latest_Performance-DetectionsPerSecond-latest.png)        | ![ip-nginx](https://raw.githubusercontent.com/51Degrees/51degrees-nginx/gh-images/perf-graph-ubuntu-latest_Performance_IPI-DetectionsPerSecond-latest.png)   |
| Varnish       | ![dd-varnish](https://raw.githubusercontent.com/51Degrees/51degrees-varnish/gh-images/perf-graph-ubuntu_DD-DetectionsPerSecond-latest.png)               | ![ip-varnish](https://raw.githubusercontent.com/51Degrees/51degrees-varnish/gh-images/perf-graph-ubuntu_IPI-DetectionsPerSecond-latest.png)             |

# How we test

These tests run a console performance example, so they measure the 51Degrees
API on its own, outside any web server or HTTP request. If language
appropriate, multiple threads are used to run the tests. For technical details,
see the example repositories on [GitHub](https://github.com/51Degrees?q=example).

NGINX and Varnish have no console example, so their figures come from HTTP
requests through NGINX or Varnish, each making one detection, with as many
concurrent requests as the machine has processors, timed in the same way. The
HTTP layer, meaning the server's own request handling and the program making
the requests, is what makes their figures lower than the other rows. Look at
their trend rather than comparing their values with the other rows.

We run performance tests regularly on GitHub Actions to track consistency over time. Throughput on a hosted runner may differ from throughput on a dedicated machine. See the [hardware benchmarks](@ref ProductSummaries_Benchmarks_Hardware) for dedicated-machine results.
