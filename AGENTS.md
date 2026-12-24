# Litter for iPhone and iPad

The iPhone and iPad app of [Local Studio](https://github.com/Students-of-Local/local-studio). It pairs with a computer running Local Studio, shows every thread on it live and continues the work: read, send, steer, stop, start, review changes, commit, push. It runs no agent, has no account and no server of its own. The Android app is [android-litter](https://github.com/Students-of-Local/android-litter).

## Architecture

- `kit/`: a Rust library that only re-exports `local-studio-remote`, a crate of the local-studio repo that holds the wire types, the encrypted link and the phone's engine: pairing, choosing a route, reconnecting, the disk cache, the outbox, merging what streams in. A change to any of that lands in local-studio (`remote/`, rows in `spec/remote.md`), then the kit's lockfile moves here.
- `apps/ios/`: Swift 6, iOS 26. `project.yml` is the project (XcodeGen); `Litter.xcodeproj` and `Generated/` are build output.
- Views are SwiftUI. Moving between them is UIKit: `UINavigationController` on iPhone, `UISplitViewController` on iPad, both drawn from `store.thread` in `App/ThreadsView.swift`. A sheet is SwiftUI, with its own `NavigationStack`.
- The app draws `Change`s and calls `Phone` methods. It never parses the wire, never retries, never merges, never sorts the inbox. Logic the Android app needs too goes into `local-studio-remote`.
- `services/`: the older `kittylitter` command line wrapper, push proxy, sign-up page and website. The app uses none of them.

## Rules

- A behavior both apps have looks and reads the same on both, each with its platform's own controls.
- What the app shows is a value. A `Change` turns one value into the next in a pure function; only `Store` and `ThreadModel` touch the phone and iOS. No flag that another callback has to clear. Two exceptions: `TranscriptList` follows the scroll view, and `ThreadModel.isLoadingOlder` holds back a second request for older messages while one is in flight.
- A streamed token redraws one row. Lists are lazy and keyed by item id. No Markdown parsing on the main thread for items that did not change.
- The device key lives in the Keychain and never leaves the device. No analytics, no third party hears about a pairing or a thread.
- Nothing claims notifications while the app is closed: there is no push service.
- No code comments, no dead code, no library where the platform has the thing.
- The store identity is fixed: `com.sigkitten.litter` (team `TZ447KHNZL`). Version numbers only go up.
- The app does not ship by itself: no workflow uploads to the App Store. `services/kittylitter` still does: a new `version` in its `Cargo.toml` on `main` starts `.github/workflows/auto-release.yml`, which publishes it to npm.

## Build

- A Mac with Xcode 26, `xcodegen`, `rustup`: `tools/kit.sh simulator`, then `cd apps/ios && xcodegen && xcodebuild -scheme Litter -destination 'generic/platform=iOS Simulator' build`. For a device: `tools/kit.sh device`.
- Against a local checkout of local-studio: set `KIT_CARGO_CONFIG` to `patch."https://github.com/Students-of-Local/local-studio".local-studio-remote.path="<checkout>/remote"`. Never commit that path.
- A host to test against, without a window: `local-studio-host --pair` from the local-studio repo prints a pairing link and its QR code.
- Against a real host, which CI does on every push: `tools/flow/get-host.sh <dir>` builds the host `kit/Cargo.lock` pins, on an Apple Silicon Mac. The model is a stub, so it needs no account. A change to what a screen says changes the words these tests look for. `tools/flow/ios.sh <empty dir> <dir>/local-studio-host <dir>/engine/eukhe <simulator id>` after `build-for-testing`: pair, send, read the thread with the computer off, continue once it is back (`LitterUITests/HostFlowTests.swift`).
