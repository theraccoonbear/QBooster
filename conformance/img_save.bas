' Probes: _SAVEIMAGE file$, handle of 32-bit images: the PNG file's length and byte checksum, and the pixels after _LOADIMAGE reads it back (varied alpha, including alpha 0 with colour); file names: no extension (".png" added), ".PNG" upper case kept, another extension (".png" appended), the name ".png", a backslash path, a "PNG" requirement; errors: empty name 64, invalid handle 258, unwritable path 5.
$CONSOLE:ONLY
$EMBED:'./assets/png/png_rgba8.png':'RGBA8'
DIM SHARED errs AS LONG
DIM img AS LONG, big AS LONG, back AS LONG, x AS LONG, y AS LONG, c AS _INTEGER64

Gone "sv_small.png"
Gone "sv_big"
Gone "sv_big.png"
Gone "SV_UP.PNG"
Gone "sv_other.jpeg.png"
Gone ".png.png"
Gone "sv_x.png"
Gone "sv_dir/shot.png"
Gone "sv_req.png"
Gone "sv_resaved.png"
IF NOT _DIREXISTS("sv_dir") THEN MKDIR "sv_dir"

img = _NEWIMAGE(8, 6, 32)
_DEST img
_DONTBLEND img
FOR y = 0 TO 5
    FOR x = 0 TO 7
        PSET (x, y), _RGBA32(x * 36, y * 51, 255 - x * 30, (x * 6 + y) * 5)
    NEXT x
NEXT y
PSET (0, 0), _RGBA32(1, 2, 3, 0)
PSET (7, 5), _RGBA32(255, 255, 255, 255)
_DEST _CONSOLE
_SAVEIMAGE "sv_small.png", img
FileInfo "sv_small.png"
back = _LOADIMAGE("sv_small.png", 32)
PRINT "reloaded"; back; _WIDTH(back); _HEIGHT(back)
_SOURCE back
FOR y = 0 TO 5
    FOR x = 0 TO 7
        c = POINT(x, y)
        PRINT HEX$(c); " ";
    NEXT x
    PRINT
NEXT y
_SOURCE _CONSOLE
PRINT "same as saved:"; Sum(back) = Sum(img)
_FREEIMAGE back

big = _NEWIMAGE(97, 61, 32)
_DEST big
FOR y = 0 TO 60
    LINE (0, y)-(96, y), _RGBA32(y * 4, 255 - y * 4, (y * 7) MOD 256, 255)
NEXT y
LINE (10, 10)-(80, 50), _RGBA32(255, 255, 0, 128), BF
LINE (0, 0)-(96, 60), _RGBA32(0, 0, 0, 200)
FOR x = 0 TO 96 STEP 3
    PSET (x, 30), _RGBA32(x, x, x, 64)
NEXT x
_DEST _CONSOLE
_SAVEIMAGE "sv_big", big
PRINT "no extension:"; _FILEEXISTS("sv_big"); _FILEEXISTS("sv_big.png")
FileInfo "sv_big.png"
back = _LOADIMAGE("sv_big.png", 32)
PRINT "big reloaded:"; _WIDTH(back); _HEIGHT(back); Sum(back); Sum(big)
_FREEIMAGE back

_SAVEIMAGE "SV_UP.PNG", img
PRINT "SV_UP.PNG:"; _FILEEXISTS("SV_UP.PNG"); _FILEEXISTS("SV_UP.PNG.png")
_SAVEIMAGE "sv_other.jpeg", img
PRINT "sv_other.jpeg:"; _FILEEXISTS("sv_other.jpeg"); _FILEEXISTS("sv_other.jpeg.png")
_SAVEIMAGE ".png", img
PRINT ".png:"; _FILEEXISTS(".png.png")
_SAVEIMAGE "sv_x.png", img
PRINT "sv_x.png:"; _FILEEXISTS("sv_x.png"); _FILEEXISTS("sv_x.png.png")
_SAVEIMAGE "sv_dir\shot.png", img
PRINT "backslash:"; _FILEEXISTS("sv_dir/shot.png")
_SAVEIMAGE "sv_req", img, "PNG"
PRINT "requirement PNG:"; _FILEEXISTS("sv_req.png")
FileInfo "sv_req.png"

back = _LOADIMAGE(_EMBEDDED$("RGBA8"), 32, "memory")
_SAVEIMAGE "sv_resaved.png", back
img = _LOADIMAGE("sv_resaved.png", 32)
PRINT "loaded PNG saved and reloaded:"; Sum(back); Sum(img)
FileInfo "sv_resaved.png"

ON ERROR GOTO handler
_SAVEIMAGE "", img
PRINT "empty name, errors"; errs
_SAVEIMAGE "sv_bad.png", -99
PRINT "handle -99, errors"; errs; _FILEEXISTS("sv_bad.png")
_SAVEIMAGE "sv_nodir/x.png", img
PRINT "missing directory, errors"; errs
SYSTEM

handler:
errs = errs + 1
PRINT "error"; ERR
RESUME NEXT

SUB Gone (fname AS STRING)
    IF _FILEEXISTS(fname) THEN KILL fname
END SUB

SUB FileInfo (fname AS STRING)
    DIM s AS STRING, i AS LONG, h AS _INTEGER64
    s = _READFILE$(fname)
    FOR i = 1 TO LEN(s)
        h = (h * 31 + ASC(s, i)) MOD 1000000007
    NEXT i
    PRINT fname; ": bytes"; LEN(s); "checksum"; h; "head "; HEX$(ASC(s, 1)); MID$(s, 2, 3)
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
