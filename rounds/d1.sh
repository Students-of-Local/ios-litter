. "$ROUNDS/lib.sh"
stub_up
tree c7; quick C
smoke C +smoke-shell +smoke-conversation +smoke-panels +keys +smoke
tree clean; quick M
sleep 30
i=0; for x in M C C M C M M C C M M C; do i=$((i+1)); app "$x$i" $x 45 1; done
