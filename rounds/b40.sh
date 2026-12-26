. "$ROUNDS/lib.sh"
stub_up
tree ab; quick A
export DIAG_WARM=1
bench trace A "" DIAG_BODIES=1 DIAG_OUT="$OUT/trace"
bench none1 A ""
for o in header editor,git,scripts breadcrumb sidebar toggles chrome composer strip parked rows minimap mask edge probes regions menu notices sheets panelcontent; do bench "off-$o" A "$o"; done
bench none2 A ""
bench most A header,sidebar,toggles,chrome,composer,strip,parked,rows,minimap,mask,edge,probes,regions,menu,notices,sheets
bench floor A header,sidebar,toggles,chrome,composer,strip,parked,rows,minimap,mask,edge,probes,regions,menu,notices,sheets,threadview,panelcontent
bench floorspin A header,sidebar,toggles,chrome,composer,strip,parked,rows,minimap,mask,edge,probes,regions,menu,notices,sheets,threadview,panelcontent DIAG_SAMPLE=spin DIAG_OUT="$OUT/floorspin"
bench none3 A ""
