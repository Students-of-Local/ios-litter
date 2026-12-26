. "$ROUNDS/lib.sh"
stub_up
[ -d "$T/S.app" ] || { tree n5; quick S; }
[ -d "$T/N.app" ] || { tree n4; quick N; }
[ -d "$T/B.app" ] || { tree base4; quick B; }
i=0; for x in S N B B N S N S B B S N; do i=$((i+1)); app "$x$i" $x 45 1; done
