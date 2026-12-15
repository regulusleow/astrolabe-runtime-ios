# Astrolabe Runtime for iOS

English | [简体中文](README.zh-CN.md)

Astrolabe Runtime for iOS exposes UIKit, Core Animation, and SwiftUI inspection
data to the Astrolabe Host so agents can inspect UI in Debug builds. Link and
embed the dynamic framework to integrate; the Runtime starts automatically when
an eligible application process loads it.

Current package release: `2.5.0`.

## Requirements

- iOS 15 or later
- Xcode with Swift 5.9 or later
- [Astrolabe Host](https://github.com/regulusleow/astrolabe#installation)
  installed and configured for a supported AI client

## Installation

Add the following package in Xcode:

```text
https://github.com/regulusleow/astrolabe-runtime-ios
```

Link and embed the `AstrolabeRuntime` product only in Debug application targets.
Existing integrations upgraded from the former static product must
verify that the framework is configured as `Embed & Sign`.

## Integration

No source integration is required. Do not import the module or add
`AppDelegate` or `SceneDelegate` lifecycle calls. The dynamic framework
installs its process-level lifecycle observer when it is loaded, starts after
application launch, and keeps the same Runtime instance across foreground and
background transitions.

The Runtime does not inspect `DEBUG` or application configuration names.
Linking and embedding the product enables it in any build configuration, so
configure the dependency and embedding in your Debug target.

Keep the app running in the foreground while inspecting it through the Host.
After the iOS app returns to the foreground, the same Runtime instance restarts
its listener. Discover the app again and take a fresh snapshot before interacting.

## Native macOS Debug apps

On macOS 15 or later, link and embed the same dynamic `AstrolabeRuntime` product in your AppKit Debug target. It starts automatically and listens on loopback. For a sandboxed Debug target, enable Incoming Connections (Server). Build ordinary Release targets without the runtime product.

The macOS runtime exposes app discovery, the AppKit view hierarchy, and native node details. It inspects visible top-level app windows even when the app loses keyboard focus. Coordinates are logical points relative to the primary display's top-left, and display metadata describes that display. Editable text and accessibility values are omitted.

## Capabilities

- Simulator and paired USB Runtime discovery.
- UIKit and Core Animation hierarchy collection.
- Frames, visibility, accessibility, text, typography, colors, borders,
  shadows, control state, images, and Auto Layout metadata.
- Node-detail lookup through opaque identifiers.
- Allowlisted, in-memory presentation patches for supported text, font, color,
  alpha, border, corner, shadow, and identified Auto Layout constraint values.

Patches never modify source code, the App binary, application models, or
persistent storage. They remain active across Host reconnections. Stopping the
Runtime, restarting its listener after an iOS background transition, or exiting
the app clears them.

### SwiftUI

SwiftUI inspection supports:

- Text content, font names and sizes, and explicit or inherited foreground colors,
  including `tint`, `secondary`, and `tertiary` styles.
- Linear-gradient colors and endpoints.
- Concatenated `Text` and `AttributedString` segments with their own fonts and colors.
- Image and SF Symbol source names, source dimensions, and rendering/resizing options.
- Basic text visibility, including opacity, screen bounds, and rectangular clipping.

## Architecture

| Target | Responsibility |
| --- | --- |
| `AstrolabeRuntimeCore` | Protocol server, routing, sessions, transport, node registry, and platform-independent patch coordination. |
| `AstrolabeRuntimeUIKit` | UIKit and Core Animation collection, attributes, layout, accessibility, and allowlisted mutations; SwiftUI semantic inspection. |
| `AstrolabeRuntime` | Automatic installer, process lifecycle coordination, SDK metadata, and dependency composition. |
| `AstrolabeRuntimeBootstrap` | Objective-C dynamic-framework load hook with no public lifecycle API. |
| `AstrolabeRuntimeObjC` | Objective-C Runtime metadata adapter and SwiftUI runtime access bridges. |

The package implements the platform-neutral Wire Protocol from
`astrolabe-protocol`. iOS-specific collection, mapping, lifecycle, and port
selection remain inside this repository.

## Development

Run the macOS-compatible tests and Debug build:

```bash
npm ci
npm test
swift test --parallel
swift build --product AstrolabeRuntime
scripts/verify-auto-start-artifact.sh
```

Run UIKit and integration tests in an iOS Simulator:

```bash
xcodebuild \
  -scheme astrolabe-runtime-ios \
  -destination 'platform=iOS Simulator,name=iPhone 16 Pro,OS=latest' \
  test
```

## Security

The Runtime listens only on a loopback TCP endpoint. USB transport also relies
on host-device pairing enforced by usbmux. Runtime inspection data is intended
for local Debug development. The application target controls whether the
framework is linked and loaded.

Temporary mutation is restricted to the Runtime-owned patch catalog. Arbitrary
selectors, method invocation, and business actions are not exposed.

## License

Astrolabe Runtime for iOS is available under the
[Apache License 2.0](LICENSE).
