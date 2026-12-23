#!/bin/sh
set -eu
case "${1:-}" in
simulator) triple=aarch64-apple-ios-sim sdk=iphonesimulator ;;
device) triple=aarch64-apple-ios sdk=iphoneos ;;
*) echo "usage: tools/kit-ios.sh simulator|device" >&2; exit 2 ;;
esac
root=$(cd "$(dirname "$0")/.." && pwd)
out="$root/apps/ios/Generated"
export IPHONEOS_DEPLOYMENT_TARGET=26.0
cd "$root/kit"
cargo ${KIT_CARGO_CONFIG:+--config "$KIT_CARGO_CONFIG"} build --release --lib --target "$triple"
library="${CARGO_TARGET_DIR:-$root/kit/target}/$triple/release/liblitter_kit.a"
bindings=$(mktemp -d)
cargo ${KIT_CARGO_CONFIG:+--config "$KIT_CARGO_CONFIG"} run --quiet -p litter-bindgen -- generate --metadata-no-deps "$library" --language swift --out-dir "$bindings"
mkdir -p "$out/$sdk" "$out/Headers"
mv "$bindings/local_studio_remote.swift" "$out/Kit.swift"
mv "$bindings/local_studio_remoteFFI.h" "$out/Headers/"
mv "$bindings/local_studio_remoteFFI.modulemap" "$out/Headers/module.modulemap"
cp "$library" "$out/$sdk/"
rm -r "$bindings"
