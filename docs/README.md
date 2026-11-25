# Kaštan Documentation

[← Project overview](../README.md)

- [Swift library](swift-library.md) — package setup, provider-neutral contracts, example, and public API.
- [Testing](testing.md) — deterministic tests and opt-in live IDOS contract checks.

## Releases

Choose a version based on changes to the public Swift API. Once the CI workflow passes for the exact
commit on `main`, tag that commit as `vMAJOR.MINOR.PATCH` and push the tag. The release workflow checks
the CI result before creating the GitHub release. Swift Package Manager uses the Git tag to resolve versions.

CLI, macOS app, and MCP releases are managed in their own repositories. Each references a version range
of the library and records its resolved version.
