# Litter

The phone app of [Local Studio](https://github.com/Students-of-Local/local-studio). It pairs with a computer running Local Studio, shows every thread on it live and continues the work: read, send, steer, stop, start, review changes, commit, push. It runs no agent, has no account and no server of its own.

## Architecture

- `kit/`: one Rust library for both apps. It only re-exports `local-studio-remote`, a crate of the local-studio repo that holds the wire types, the encrypted link and the phone's engine: pairing, choosing a route, reconnecting, the disk cache, the outbox, merging what streams in. A change to any of that lands in local-studio (`remote/`, rows in `spec/remote.md`), then the kit's lockfile moves here.
- `apps/ios/`: SwiftUI, iOS 26. `project.yml` is the project (XcodeGen); `Litter.xcodeproj` and `Generated/` are build output.
- `apps/android/`: Kotlin and Jetpack Compose, minSdk 26.
- The apps draw `Change`s and call `Phone` methods. They never parse the wire, never retry, never merge, never sort the inbox. Logic both apps need goes into the kit.
- `services/`: the older `kittylitter` command line wrapper, push proxy, sign-up page and website. The app uses none of them.

## Rules

- A behavior the two apps share looks and reads the same on both, each with its platform's own controls.
- A streamed token redraws one row. Lists are lazy and keyed by item id. No Markdown parsing on the main thread for items that did not change.
- The device key lives in the platform's secure store and never leaves the device. No analytics, no third party hears about a pairing or a thread.
- Nothing claims notifications while the app is closed: there is no push service.
- No code comments, no dead code, no library where the platform has the thing.
- Store identities are fixed: iOS `com.sigkitten.litter` (team `TZ447KHNZL`), Android `com.sigkitten.litter.android`. Version numbers only go up.
- Neither app ships by itself: no workflow uploads to the App Store or Google Play. `services/kittylitter` still does: a new `version` in its `Cargo.toml` on `main` starts `.github/workflows/auto-release.yml`, which publishes it to npm.

## Build

- iOS (a Mac with Xcode 26, `xcodegen`, `rustup`): `tools/kit-ios.sh simulator`, then `cd apps/ios && xcodegen && xcodebuild -scheme Litter -destination 'generic/platform=iOS Simulator' build`. For a device: `tools/kit-ios.sh device`.
- Android (JDK 17, the SDK, `ANDROID_NDK_HOME`, `rustup`): `cd apps/android && ./gradlew :app:assembleDebug :app:lintDebug`. Gradle runs `tools/kit-android.sh` first.
- Against a local checkout of local-studio: set `KIT_CARGO_CONFIG` to `patch."https://github.com/Students-of-Local/local-studio".local-studio-remote.path="<checkout>/remote"`. Never commit that path.
- A host to test against, without a window: `local-studio-host --pair` from the local-studio repo prints a pairing link and its QR code.
- Both apps against a real host, which CI does on every push: `tools/flow/get-host.sh <dir>` builds the host `kit/Cargo.lock` pins, on Linux x86-64 or an Apple Silicon Mac. The model is a stub, so it needs no account. A change to what a screen says changes the words these scripts look for.
  - Android: `python3 tools/flow/android.py <empty dir> <dir>/local-studio-host <dir>/engine/eukhe <folder for screenshots>` drives the app installed on the one connected emulator: pair, send, run a tool, read its changes, lose the network, Stop, leave the app, search, restart without the computer.
  - iPhone: `tools/flow/ios.sh <empty dir> <dir>/local-studio-host <dir>/engine/eukhe <simulator id>` after `build-for-testing`: pair, send, read the thread with the computer off, continue once it is back (`LitterUITests/HostFlowTests.swift`).
