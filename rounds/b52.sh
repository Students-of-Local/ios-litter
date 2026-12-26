. "$ROUNDS/lib.sh"
stub_up
tree n3i; quick I
bench trace I "" DIAG_WARM=1 DIAG_BODIES=1 DIAG_OUT="$OUT/trace"
tree n3; quick N
bench spin1 N "" DIAG_WARM=1 DIAG_SAMPLE=spin DIAG_OUT="$OUT/spin1"
bench spin2 N "" DIAG_WARM=1 DIAG_SAMPLE=spin DIAG_OUT="$OUT/spin2"
bench plain N "" DIAG_WARM=1 DIAG_OUT="$OUT/plain"
bench graph N "" DIAG_GRAPH=1 AG_PROFILE=1 DIAG_WARM=1 DIAG_OUT="$OUT/graph"
find /var/folders /private/tmp /tmp -name 'switch.json' -o -name draft.json -o -name panel.json 2>/dev/null | while read f; do cp "$f" "$OUT/"; done
