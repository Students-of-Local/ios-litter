. "$ROUNDS/lib.sh"
stub_up
tree base; quick B
for f in picker palette model; do shots B old $f; done
tree n2; quick N || exit 0; grep 'warning:' "$OUT/build-N.log" | grep macos/Sources | sort | uniq -c
for f in picker palette model; do shots N new $f; done
bench singles1 N "" DIAG_LAB=singles; grep '^LAB' "$OUT/singles1.log" | grep -v ROW
bench singles2 N "" DIAG_LAB=singles; grep '^LAB' "$OUT/singles2.log" | grep -v ROW
bench n-1 N "" DIAG_WARM=1 DIAG_ONLY=palette
bench b-1 B "" DIAG_WARM=1 DIAG_ONLY=palette
bench b-2 B "" DIAG_WARM=1 DIAG_ONLY=palette
bench n-2 N "" DIAG_WARM=1 DIAG_ONLY=palette
