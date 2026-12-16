' Probes: _LOADIMAGE(file$, 32) and (data$, 32, "memory") return values: a PNG written to disk and loaded by name (also with a backslash path and with the mode omitted while _DEST is a 32-bit image) gives the same pixels as the memory form; a missing file, an empty file, an empty name, a truncated PNG, a PNG without IEND and non-image data give -1 in both forms; a PNG with a wrong CRC loads; mode 16 raises error 5; requirements are case-insensitive; handles are reused like _NEWIMAGE's.
$CONSOLE:ONLY
$EMBED:'./assets/png/png_rgba8.png':'RGBA8'
$EMBED:'./assets/png/png_pal4_trns.png':'PAL4T'
$EMBED:'./assets/png/bad_truncated.png':'TRUNC'
$EMBED:'./assets/png/bad_noiend.png':'NOIEND'
$EMBED:'./assets/png/bad_crc.png':'BADCRC'
$EMBED:'./assets/png/bad_text.txt':'TEXT'
DIM SHARED errs AS LONG
DIM img AS LONG, img2 AS LONG, scr AS LONG

WriteFile "ld_rgba8.png", _EMBEDDED$("RGBA8")
WriteFile "ld_pal4t.png", _EMBEDDED$("PAL4T")
WriteFile "ld_trunc.png", _EMBEDDED$("TRUNC")
WriteFile "ld_noiend.png", _EMBEDDED$("NOIEND")
WriteFile "ld_badcrc.png", _EMBEDDED$("BADCRC")
WriteFile "ld_text.png", _EMBEDDED$("TEXT")
WriteFile "ld_empty.png", ""
IF NOT _DIREXISTS("ld_dir") THEN MKDIR "ld_dir"
WriteFile "ld_dir/pal4t.png", _EMBEDDED$("PAL4T")

img = _LOADIMAGE("ld_rgba8.png", 32)
PRINT "file rgba8:"; img; _WIDTH(img); _HEIGHT(img); Sum(img)
img2 = _LOADIMAGE(_EMBEDDED$("RGBA8"), 32, "memory")
PRINT "memory rgba8:"; img2; _WIDTH(img2); _HEIGHT(img2); Sum(img2)
_FREEIMAGE img
_FREEIMAGE img2
img = _LOADIMAGE("ld_pal4t.png", 32)
PRINT "file pal4t:"; img; Sum(img)
_FREEIMAGE img
img = _LOADIMAGE("ld_dir\pal4t.png", 32)
PRINT "backslash path:"; img; Sum(img)
_FREEIMAGE img
img = _LOADIMAGE(_EMBEDDED$("PAL4T"), 32, "MEMORY")
PRINT "MEMORY upper:"; img; Sum(img)
_FREEIMAGE img
img = _LOADIMAGE(_EMBEDDED$("PAL4T"), 32, "Memory, adaptive")
PRINT "Memory, adaptive:"; img; Sum(img)
_FREEIMAGE img
img = _LOADIMAGE(_EMBEDDED$("PAL4T"), 32, "none memory")
PRINT "none memory:"; img; Sum(img)
_FREEIMAGE img
img = _LOADIMAGE(_EMBEDDED$("BADCRC"), 32, "memory")
PRINT "bad CRC memory:"; img; Sum(img)
_FREEIMAGE img
img = _LOADIMAGE("ld_badcrc.png", 32)
PRINT "bad CRC file:"; img; Sum(img)
_FREEIMAGE img

scr = _NEWIMAGE(4, 4, 32)
_DEST scr
img = _LOADIMAGE("ld_rgba8.png")
_DEST _CONSOLE
PRINT "mode omitted, 32-bit dest:"; img; _WIDTH(img); Sum(img)
_FREEIMAGE img
_FREEIMAGE scr

PRINT "missing file:"; _LOADIMAGE("ld_nosuch.png", 32)
PRINT "empty file:"; _LOADIMAGE("ld_empty.png", 32)
PRINT "empty name:"; _LOADIMAGE("", 32)
PRINT "empty memory:"; _LOADIMAGE("", 32, "memory")
PRINT "truncated file:"; _LOADIMAGE("ld_trunc.png", 32)
PRINT "truncated memory:"; _LOADIMAGE(_EMBEDDED$("TRUNC"), 32, "memory")
PRINT "no IEND file:"; _LOADIMAGE("ld_noiend.png", 32)
PRINT "no IEND memory:"; _LOADIMAGE(_EMBEDDED$("NOIEND"), 32, "memory")
PRINT "text file:"; _LOADIMAGE("ld_text.png", 32)
PRINT "text memory:"; _LOADIMAGE(_EMBEDDED$("TEXT"), 32, "memory")
PRINT "PNG bytes without memory:"; _LOADIMAGE(_EMBEDDED$("RGBA8"), 32)
PRINT "file name with memory:"; _LOADIMAGE("ld_rgba8.png", 32, "memory")

ON ERROR GOTO handler
img = 7
img = _LOADIMAGE("ld_rgba8.png", 16)
PRINT "mode 16:"; img; "errors"; errs
img = 7
img = _LOADIMAGE("ld_nosuch.png", 16)
PRINT "mode 16, missing file:"; img; "errors"; errs
img = _NEWIMAGE(2, 2, 32)
PRINT "next handle after the failures:"; img
SYSTEM

handler:
errs = errs + 1
PRINT "error"; ERR
RESUME NEXT

SUB WriteFile (fname AS STRING, bytes AS STRING)
    DIM f AS INTEGER
    IF _FILEEXISTS(fname) THEN KILL fname
    f = FREEFILE
    OPEN fname FOR BINARY AS #f
    PUT #f, , bytes
    CLOSE #f
END SUB

FUNCTION Sum&& (img AS LONG)
    DIM x AS LONG, y AS LONG, c AS _INTEGER64, h AS _INTEGER64
    _SOURCE img
    FOR y = 0 TO _HEIGHT(img) - 1
        FOR x = 0 TO _WIDTH(img) - 1
            c = POINT(x, y)
            h = (h * 31 + c) MOD 1000000007
        NEXT x
    NEXT y
    _SOURCE _CONSOLE
    Sum&& = h
END FUNCTION
