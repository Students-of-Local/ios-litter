#!/usr/bin/env bash
set -euo pipefail

scripts="$(cd "$(dirname "$0")/.." && pwd)"
root="$(mktemp -d)"
trap 'rm -rf "$root"' EXIT
ios="$root/apps/ios"
out="$ios/GeneratedRust"
tools="$root/tools/scripts"
ghost="$root/shared/third_party/ghostty"
mkdir -p "$ios/scripts" "$tools" "$ghost/include" "$root/bin" "$root/Platforms/iPhoneOS.platform"
cp "$scripts"/build-{ghostty,rust}.sh "$ios/scripts/"
touch "$ghost/build.zig" "$tools/load-sccache-aws-creds.sh"
echo 'ghostty_surface_write external_pty_write GHOSTTY_PLATFORM_IOS' > "$ghost/include/ghostty.h"
mkdir -p "$root/SDKs/MacOSX.sdk/usr/lib"
echo arm64-macos > "$root/SDKs/MacOSX.sdk/usr/lib/libSystem.tbd"

# Stop at the boundary between Ghostty and the Rust build.
echo 'exit 42' > "$ios/scripts/sync-codex.sh"
echo 'exit 0' > "$ios/scripts/sync-ghostty.sh"
echo 'exit 0' > "$tools/update-alleycat-main.sh"
echo 'echo "$ROOT/bin/zig"' > "$tools/resolve-ghostty-zig.sh"
echo 'echo fixture' > "$root/bin/git"
cat > "$root/bin/zig" <<'EOF'
#!/usr/bin/env bash
set -eu
echo "$*" >> "$ROOT/calls"
if [ ! -f "$ROOT/missing" ]; then
    mkdir -p "${!#}/lib"
    echo "$*" > "${!#}/lib/ghostty-internal.a"
fi
EOF
chmod +x "$root/bin/"* "$ios/scripts/"* "$tools/"*

run() {
    : > "$root/calls"
    env -i PATH="$root/bin:/usr/bin:/bin" ROOT="$root" GHOSTTY_XCODE_DEVELOPER_DIR="$root" \
        GHOSTTY_CLT_DEVELOPER_DIR="$root" "$ios/scripts/$1.sh" "${@:2}"
}
rust() {
    local status=0
    run build-rust --preserve-current --skip-bindings "$@" || status=$?
    test "$status" = 42
}

run build-ghostty
test "$(wc -l < "$root/calls" | tr -d ' ')" = 3
cp "$root/calls" "$root/full"
echo "build -Dlitter-ios-static=true -Dapp-runtime=none -Drenderer=metal -Dfont-backend=coretext \
-Demit-exe=false -Demit-lib-vt=false -Demit-xcframework=false -Demit-macos-app=false -Demit-docs=false \
-Demit-terminfo=false -Demit-termcap=false -Demit-themes=false -Demit-webdata=false -Di18n=false -Dsentry=false \
-Dtarget=aarch64-ios.18.0-simulator -Dcpu=apple_a17 -Doptimize=ReleaseFast --prefix $out/ghostty-build/ios-sim" > "$root/sim"
grep -Fxq -f "$root/sim" "$root/full"
grep -Fq -- '-Dtarget=aarch64-ios.18.0 -Doptimize=ReleaseFast' "$root/full"
grep -Fq -- '-Dtarget=aarch64-ios.18.0-macabi -Dcpu=apple_m1' "$root/full"
rm "$out/ios-sim/libghostty.a"
echo keep > "$out/ios-device/libghostty.a"
echo keep > "$out/ios-macabi/libghostty.a"
rust --fast-sim > "$root/log"
grep -Fq "$out/ios-sim/libghostty.a" "$root/log"
grep -Fq "$out/Headers/ghostty.h" "$root/log"
if grep -Eq 'ios-(device|macabi)/libghostty.a' "$root/log"; then exit 1; fi
cmp "$root/sim" "$root/calls"
cmp "$root/sim" "$out/ios-sim/libghostty.a"
grep -qx keep "$out/ios-device/libghostty.a"
grep -qx keep "$out/ios-macabi/libghostty.a"
rust --fast-sim
test ! -s "$root/calls"
rm "$out/Headers/ghostty.h"
rust --fast-sim --fast-device
test ! -s "$root/calls"
rust --fast-sim
cmp "$root/sim" "$root/calls"
cmp "$ghost/include/ghostty.h" "$out/Headers/ghostty.h"

rm -rf "$out"
rust --fast-sim
cmp "$root/sim" "$root/calls"
cmp "$ghost/include/ghostty.h" "$out/Headers/ghostty.h"
test ! -e "$out/ios-device/libghostty.a"
test ! -e "$out/ios-macabi/libghostty.a"
for mode in '' --fast-device --fast-macabi; do
    rm -rf "$out"
    rust ${mode:+"$mode"}
    cmp "$root/full" "$root/calls"
done
if run build-ghostty --sim-only extra; then exit 1; fi
test ! -s "$root/calls"
if run build-ghostty --unknown; then exit 1; fi
test ! -s "$root/calls"
touch "$root/missing"
if run build-ghostty --sim-only; then exit 1; fi
cmp "$root/sim" "$root/calls"
echo 'Ghostty build selection passed'
