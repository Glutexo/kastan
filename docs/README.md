# Kaštan Documentation

[← Project overview](../README.md)

- [Swift library](swift-library.md) — package setup, provider-neutral contracts, example, and public API.
- [Testing](testing.md) — deterministic tests and opt-in live IDOS contract checks.

## Releases

Choose a version based on changes to the package products and public Swift API. Once CI passes for the
exact commit on `main`, create an annotated `MAJOR.MINOR.PATCH` tag such as `0.11.0` and push it.
The release workflow verifies the CI result and creates a GitHub release. Swift Package Manager
resolves the library from the Git tag.

CLI, macOS app, and MCP releases are managed in their own repositories. Each references a version range
of the library and records its resolved version.
