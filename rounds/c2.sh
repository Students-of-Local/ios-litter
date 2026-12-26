. "$ROUNDS/lib.sh"
stub_up
tree abl; quick A
export DIAG_WARM=1 DIAG_ONLY=switch,burst
for n in 1 2 3; do for o in none controls composer strip scripts,editor,git toggles sidebar mask edge minimap probes footer visibility room phase distance visibility,room,phase,distance,probes; do bench "$o-$n" A "$o" DIAG_OUT="$OUT/$o-$n"; done; done
