' Probes: _LOADIMAGE(_EMBEDDED$(...), 32, "memory") of copies of SSS's embedded PNGs, one per form SSS uses (RGBA 8, RGB 8, palette 4-bit, palette 8-bit with 255 entries, palette 8-bit with tRNS; sRGB, gAMA, cHRM, bKGD, pHYs, tIME and tEXt chunks): size, a pixel checksum and sample pixels. Sources and licences: conformance/assets/sss/README.md.
$CONSOLE:ONLY
$EMBED:'./assets/sss/narrator_base.png':'NARBASE'
$EMBED:'./assets/sss/evasive_roll.png':'EVASIVE'
$EMBED:'./assets/sss/dock_bg.png':'DOCKBG'
$EMBED:'./assets/sss/cogikel_heavy_industries.png':'COGIKEL'
$EMBED:'./assets/sss/just_juliaing.png':'JULIA'
$EMBED:'./assets/sss/planet-06-clean.png':'PLANET06'
Probe "narrator_base", _EMBEDDED$("NARBASE")
Probe "evasive_roll", _EMBEDDED$("EVASIVE")
Probe "dock_bg", _EMBEDDED$("DOCKBG")
Probe "cogikel_heavy_industries", _EMBEDDED$("COGIKEL")
Probe "just_juliaing", _EMBEDDED$("JULIA")
Probe "planet-06-clean", _EMBEDDED$("PLANET06")
SYSTEM

SUB Probe (label AS STRING, png AS STRING)
    DIM img AS LONG, x AS LONG, y AS LONG, w AS LONG, h AS LONG, c AS _INTEGER64, sum AS _INTEGER64
    img = _LOADIMAGE(png, 32, "memory")
    w = _WIDTH(img)
    h = _HEIGHT(img)
    _SOURCE img
    FOR y = 0 TO h - 1
        FOR x = 0 TO w - 1
            c = POINT(x, y)
            sum = (sum * 31 + c) MOD 1000000007
        NEXT x
    NEXT y
    PRINT label; ": handle"; img; "size"; w; h; "sum"; sum
    PRINT "  samples:";
    FOR y = 0 TO 4
        c = POINT((w - 1) * y \ 4, (h - 1) * (4 - y) \ 4)
        PRINT " "; HEX$(c);
        c = POINT(w \ 2, (h - 1) * y \ 4)
        PRINT " "; HEX$(c);
    NEXT y
    PRINT
    _SOURCE _CONSOLE
    _FREEIMAGE img
END SUB
