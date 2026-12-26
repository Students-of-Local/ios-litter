. "$ROUNDS/lib.sh"
stub_up
tree k7; quick K8; grep 'warning:' "$OUT/build-K8.log" | grep macos/Sources | sort | uniq -c
smoke K8 +smoke-shell +smoke-conversation +smoke-panels +keys +smoke
