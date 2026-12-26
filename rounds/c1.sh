. "$ROUNDS/lib.sh"
stub_up
tree n5; quick S
tree base4; quick B
sleep 60
for n in 1 2 3 4 5; do app "B$n" B 45 1; app "S$n" S 45 1; done
