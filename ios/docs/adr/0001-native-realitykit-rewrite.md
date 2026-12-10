# Native Swift and RealityKit rewrite

**Status:** accepted

The web game is SvelteKit plus Three.js on a canvas. The iOS app needs to be a real App Store product, and SceneKit was soft-deprecated at WWDC 2025. We chose a full SwiftUI + RealityKit rewrite with the game logic and procedural art ported to Swift, rather than wrapping the web build in WKWebView or Capacitor, and rather than adopting Unity or Godot.

**Why:** this is the only path that gives a genuinely native feel, first-class Game Center, iCloud and StoreKit, a future-proof 3D framework, and no App Review risk from a web-wrapper presentation. It matches the working Word Rope native pipeline. SceneKit was rejected because it is in maintenance mode.

**Consequences:** the app shares no runtime code with the web game, so every rule and every test must be ported. The web `docs/SPEC.md` stays the source of truth for shared rules, and the iOS app carries its own spec and tests. RealityKit's renderer, materials and effects differ from Three.js; the render spike must prove the frame budget before content expands. The web build remains untouched and independently deployable.
