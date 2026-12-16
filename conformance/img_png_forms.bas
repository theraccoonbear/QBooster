' Probes: _LOADIMAGE(data$, 32, "memory") of a PNG in each colour type and bit depth (grey 1/2/4/8/16, grey+alpha 8/16, RGB 8/16, RGBA 8/16, palette 1/2/4/8, tRNS on palette, grey and RGB, Adam7 interlace): the handle, _WIDTH, _HEIGHT and every pixel from POINT. Fixtures: conformance/assets/png/README.md.
$CONSOLE:ONLY
$EMBED:'./assets/png/png_grey1.png':'GREY1'
$EMBED:'./assets/png/png_grey2.png':'GREY2'
$EMBED:'./assets/png/png_grey4.png':'GREY4'
$EMBED:'./assets/png/png_grey8.png':'GREY8'
$EMBED:'./assets/png/png_grey16.png':'GREY16'
$EMBED:'./assets/png/png_grey4_trns.png':'GREY4T'
$EMBED:'./assets/png/png_grey8_trns.png':'GREY8T'
$EMBED:'./assets/png/png_greya8.png':'GREYA8'
$EMBED:'./assets/png/png_greya16.png':'GREYA16'
$EMBED:'./assets/png/png_rgb8.png':'RGB8'
$EMBED:'./assets/png/png_rgb16.png':'RGB16'
$EMBED:'./assets/png/png_rgb8_trns.png':'RGB8T'
$EMBED:'./assets/png/png_rgba8.png':'RGBA8'
$EMBED:'./assets/png/png_rgba16.png':'RGBA16'
$EMBED:'./assets/png/png_pal1.png':'PAL1'
$EMBED:'./assets/png/png_pal2.png':'PAL2'
$EMBED:'./assets/png/png_pal4.png':'PAL4'
$EMBED:'./assets/png/png_pal4_trns.png':'PAL4T'
$EMBED:'./assets/png/png_pal8.png':'PAL8'
$EMBED:'./assets/png/png_pal8_trns.png':'PAL8T'
$EMBED:'./assets/png/png_rgba8_adam7.png':'RGBA8I'
$EMBED:'./assets/png/png_pal4_adam7.png':'PAL4I'

Dump "grey1", _EMBEDDED$("GREY1")
Dump "grey2", _EMBEDDED$("GREY2")
Dump "grey4", _EMBEDDED$("GREY4")
Dump "grey8", _EMBEDDED$("GREY8")
Dump "grey16", _EMBEDDED$("GREY16")
Dump "grey4 tRNS", _EMBEDDED$("GREY4T")
Dump "grey8 tRNS", _EMBEDDED$("GREY8T")
Dump "grey+alpha8", _EMBEDDED$("GREYA8")
Dump "grey+alpha16", _EMBEDDED$("GREYA16")
Dump "rgb8", _EMBEDDED$("RGB8")
Dump "rgb16", _EMBEDDED$("RGB16")
Dump "rgb8 tRNS", _EMBEDDED$("RGB8T")
Dump "rgba8", _EMBEDDED$("RGBA8")
Dump "rgba16", _EMBEDDED$("RGBA16")
Dump "pal1", _EMBEDDED$("PAL1")
Dump "pal2", _EMBEDDED$("PAL2")
Dump "pal4", _EMBEDDED$("PAL4")
Dump "pal4 tRNS", _EMBEDDED$("PAL4T")
Dump "pal8", _EMBEDDED$("PAL8")
Dump "pal8 tRNS", _EMBEDDED$("PAL8T")
Dump "rgba8 adam7", _EMBEDDED$("RGBA8I")
Dump "pal4 adam7", _EMBEDDED$("PAL4I")
SYSTEM

SUB Dump (label AS STRING, png AS STRING)
    DIM img AS LONG, x AS LONG, y AS LONG, c AS _INTEGER64
    img = _LOADIMAGE(png, 32, "memory")
    PRINT label; ": handle"; img; "size"; _WIDTH(img); _HEIGHT(img)
    _SOURCE img
    FOR y = 0 TO _HEIGHT(img) - 1
        FOR x = 0 TO _WIDTH(img) - 1
            c = POINT(x, y)
            PRINT HEX$(c); " ";
        NEXT x
        PRINT
    NEXT y
    _SOURCE _CONSOLE
    _FREEIMAGE img
END SUB
