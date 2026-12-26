. "$ROUNDS/lib.sh"
stub_up
tree fin; quick N; grep 'warning:' "$OUT/build-N.log" | grep macos/Sources | sort | uniq -c
smoke N +smoke-shell +smoke-conversation +smoke-panels +keys +smoke
shots N new
tree clean; quick L; shots L old
tree clean cc4bf3622; quick M
sleep 60
i=0; for x in M N N M N M M N M N N M; do i=$((i+1)); app "$x$i" $x 45 1; done
