# 🌰 Kaštan

Kaštan is a Swift library for occasional personal public-transport searches. It provides provider-neutral models
and search APIs for connections, station boards, station timetables, and service details. Its built-in IDOS
provider reads public web pages, which may change independently of the library.

## Quick start

Add the package to your Swift project and depend on the `Kastan` product. It requires Swift 6.3 or newer.

```swift
.package(url: "https://github.com/Glutexo/kastan.git", .upToNextMinor(from: "0.10.1"))
```

The [Swift library guide](docs/swift-library.md) includes a complete example and describes the public API.
The [documentation index](docs/README.md) also covers local tests, live IDOS checks, and releases.

## Kaštan applications

- [Command-line interface](https://github.com/Glutexo/kastan-cli) for macOS, Windows, and Linux.
- [Native macOS application](https://github.com/Glutexo/kastan-macos) for connections, station boards, and timetables.
- [MCP server](https://github.com/Glutexo/kastan-mcp) for local stdio and authenticated remote Streamable HTTP.
