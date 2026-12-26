. "$ROUNDS/lib.sh"
stub_up
tree fin 9af597d6f; quick Z; grep 'warning:' "$OUT/build-Z.log" | grep macos/Sources | sort | uniq -c
smoke Z +smoke-shell +smoke-conversation +smoke-panels +keys +smoke
touch "$OUT/stop"
