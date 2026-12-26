. "$ROUNDS/lib.sh"
stub_up
[ -d "$T/B.app" ] || { tree base; quick B; }
tree n4; quick N || exit 0; grep 'warning:' "$OUT/build-N.log" | grep macos/Sources | sort | uniq -c
smoke N +smoke-shell +keys
for k in 1 2 3; do for a in $([ $((k % 2)) = 1 ] && echo B N || echo N B); do bench $a-$k $a "" DIAG_WARM=1 DIAG_ONLY=switch,sidebar,panel,palette,send; done; done
i=0; for a in B N N B B N; do i=$((i+1)); app $a$i $a 45 1; done
