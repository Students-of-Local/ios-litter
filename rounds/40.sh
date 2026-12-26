. "$ROUNDS/lib.sh"
stub_up
tree d0; quick D
bench cold1 D "" DIAG_COLD=1 DIAG_SAMPLE=spin DIAG_OUT="$OUT/cold1"
bench cold2 D "" DIAG_COLD=1 DIAG_SAMPLE=spin DIAG_OUT="$OUT/cold2"
bench cold3 D "" DIAG_COLD=1 DIAG_OUT="$OUT/cold3"
bench spin D "" DIAG_SAMPLE=spin DIAG_OUT="$OUT/spin"
bench plain D "" DIAG_BODIES=1 DIAG_OUT="$OUT/plain"
bench graph D "" DIAG_GRAPH=1 AG_PROFILE=1 DIAG_OUT="$OUT/graph"
find /var/folders /private/tmp /tmp -name 'switch.json' -o -name draft.json -o -name panel.json 2>/dev/null | while read f; do cp "$f" "$OUT/"; done
app s1 D 45 1 DIAG_SAMPLE=spin
app idle D 20 1 DIAG_SHORT=1 STRESS_SKIP=jump,burst,recent,back,forward,step,newThread,followUp,failedStart,pendingAction,close,focus,palette,terminal,panel,sidebar,scroll,click,settings,keyWindow
