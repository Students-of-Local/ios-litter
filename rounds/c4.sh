. "$ROUNDS/lib.sh"
stub_up
tree k7; quick K7; grep 'warning:' "$OUT/build-K7.log" | grep macos/Sources | sort | uniq -c
smoke K7 +smoke-shell +smoke-conversation +smoke-panels +keys +smoke
