. "$ROUNDS/lib.sh"
stub_up
tree abl2; quick A
bench none-1 A "" DIAG_ONLY=nothing,noop,switch
bench sidebar-1 A "sidebar" DIAG_ONLY=nothing,noop,switch
bench header-1 A "header" DIAG_ONLY=nothing,noop,switch
bench dock-1 A "composer,strip" DIAG_ONLY=nothing,noop,switch
bench minimap-1 A "minimap,mask,edge,probes" DIAG_ONLY=nothing,noop,switch
bench only-timeline-1 A "sidebar,header,composer,strip,toggles,chrome,notices,panelcontent" DIAG_ONLY=nothing,noop,switch
bench no-rows-1 A "sidebar,header,composer,strip,toggles,chrome,notices,panelcontent,rows" DIAG_ONLY=nothing,noop,switch
bench no-timelines-1 A "sidebar,header,composer,strip,toggles,chrome,notices,panelcontent,timelines" DIAG_ONLY=nothing,noop,switch
bench empty-1 A "sidebar,header,composer,strip,toggles,chrome,notices,panelcontent,threadview" DIAG_ONLY=nothing,noop,switch
bench empty-2 A "sidebar,header,composer,strip,toggles,chrome,notices,panelcontent,threadview" DIAG_ONLY=nothing,noop,switch
bench no-timelines-2 A "sidebar,header,composer,strip,toggles,chrome,notices,panelcontent,timelines" DIAG_ONLY=nothing,noop,switch
bench no-rows-2 A "sidebar,header,composer,strip,toggles,chrome,notices,panelcontent,rows" DIAG_ONLY=nothing,noop,switch
bench only-timeline-2 A "sidebar,header,composer,strip,toggles,chrome,notices,panelcontent" DIAG_ONLY=nothing,noop,switch
bench minimap-2 A "minimap,mask,edge,probes" DIAG_ONLY=nothing,noop,switch
bench dock-2 A "composer,strip" DIAG_ONLY=nothing,noop,switch
bench header-2 A "header" DIAG_ONLY=nothing,noop,switch
bench sidebar-2 A "sidebar" DIAG_ONLY=nothing,noop,switch
bench none-2 A "" DIAG_ONLY=nothing,noop,switch
bench none-3 A "" DIAG_ONLY=nothing,noop,switch
bench sidebar-3 A "sidebar" DIAG_ONLY=nothing,noop,switch
bench header-3 A "header" DIAG_ONLY=nothing,noop,switch
bench dock-3 A "composer,strip" DIAG_ONLY=nothing,noop,switch
bench minimap-3 A "minimap,mask,edge,probes" DIAG_ONLY=nothing,noop,switch
bench only-timeline-3 A "sidebar,header,composer,strip,toggles,chrome,notices,panelcontent" DIAG_ONLY=nothing,noop,switch
bench no-rows-3 A "sidebar,header,composer,strip,toggles,chrome,notices,panelcontent,rows" DIAG_ONLY=nothing,noop,switch
bench no-timelines-3 A "sidebar,header,composer,strip,toggles,chrome,notices,panelcontent,timelines" DIAG_ONLY=nothing,noop,switch
bench empty-3 A "sidebar,header,composer,strip,toggles,chrome,notices,panelcontent,threadview" DIAG_ONLY=nothing,noop,switch
