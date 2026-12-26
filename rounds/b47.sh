. "$ROUNDS/lib.sh"
stub_up
tree base; quick B
tree t1; quick S
for n in 1 2 3; do app "B$n" B 45 1; app "S$n" S 45 1; done
