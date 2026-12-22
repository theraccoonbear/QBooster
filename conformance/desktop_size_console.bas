' _DESKTOPWIDTH and _DESKTOPHEIGHT in a $CONSOLE:ONLY program (no display): libqb func__desktopwidth, func__desktopheight; ADR-1343
$CONSOLE:ONLY
Dim w As Long, h As Long
w = _DesktopWidth
h = _DesktopHeight
Print w; h
Print _DesktopWidth; _DesktopHeight
Print _DesktopWidth + _DesktopHeight
SYSTEM
