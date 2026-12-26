. "$ROUNDS/lib.sh"
stub_up
tree fade; quick F
export DIAG_WARM=1 DIAG_ONLY=noop,switch,burst
for n in 1 2 3 4; do for o in none fade fade,stay; do bench "$o-$n" F "$o" DIAG_OUT="$OUT/$o-$n"; done; for o in fade,stay fade none; do bench "$o-1$n" F "$o" DIAG_OUT="$OUT/$o-1$n"; done; done
