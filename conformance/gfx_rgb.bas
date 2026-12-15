' Colour functions: _RGB32 (1 to 4 arguments), _RGBA32, _RGB/_RGBA on 32-bit and text destinations, _RED32/_GREEN32/_BLUE32/_ALPHA32
$CONSOLE:ONLY
DIM v(8) AS LONG, i AS INTEGER, r AS INTEGER, g AS INTEGER, b AS INTEGER
DIM img AS LONG, t AS LONG, s AS STRING
DIM c(5) AS _UNSIGNED LONG
v(0) = -70000: v(1) = -1: v(2) = 0: v(3) = 1: v(4) = 127: v(5) = 128: v(6) = 255: v(7) = 256: v(8) = 70000

PRINT "_RGB32 and _RGBA32 clamping"
FOR i = 0 TO 8
    PRINT v(i); HEX$(_RGB32(v(i), 0, 0)); " "; HEX$(_RGB32(0, v(i), 0)); " "; HEX$(_RGB32(0, 0, v(i))); " ";
    PRINT HEX$(_RGB32(v(i))); " "; HEX$(_RGB32(v(i), 100)); " "; HEX$(_RGB32(100, v(i))); " ";
    PRINT HEX$(_RGB32(1, 2, 3, v(i))); " "; HEX$(_RGBA32(v(i), 2, 3, 4)); " "; HEX$(_RGBA32(1, 2, 3, v(i)))
NEXT i
PRINT HEX$(_RGB32(2.5, 3.5, 254.5)); " "; HEX$(_RGBA32(0.5, 1.5, -0.5, 127.5))

PRINT "channel extraction"
c(0) = 0: c(1) = &HFFFFFFFF~&: c(2) = &H12345678~&: c(3) = &H80FF7F01~&: c(4) = &H7F000080~&: c(5) = &HFF~&
FOR i = 0 TO 5
    PRINT HEX$(c(i)); _ALPHA32(c(i)); _RED32(c(i)); _GREEN32(c(i)); _BLUE32(c(i))
NEXT i

PRINT "_RGB and _RGBA with a 32-bit destination"
img = _NEWIMAGE(4, 4, 32)
_DEST img
FOR i = 0 TO 8
    c(0) = _RGB(v(i), 7, 9): c(1) = _RGBA(v(i), 7, 9, 200): c(2) = _RGBA(1, 2, 3, v(i)): c(3) = _RGB(3, v(i), v(i))
    _DEST _CONSOLE
    PRINT HEX$(c(0)); " "; HEX$(c(1)); " "; HEX$(c(2)); " "; HEX$(c(3))
    _DEST img
NEXT i
_DEST _CONSOLE

PRINT "_RGB and _RGBA with a text destination (nearest of 16 palette entries)"
FOR r = 0 TO 255 STEP 51
    s = ""
    FOR g = 0 TO 255 STEP 51
        FOR b = 0 TO 255 STEP 51
            s = s + HEX$(_RGB(r, g, b))
        NEXT b
        s = s + " "
    NEXT g
    PRINT s
NEXT r
FOR r = 0 TO 255 STEP 85
    s = ""
    FOR g = 0 TO 255 STEP 85
        FOR b = 0 TO 255 STEP 85
            s = s + HEX$(_RGBA(r, g, b, 0)) + HEX$(_RGB(r + 20, g - 20, b + 30))
        NEXT b
        s = s + " "
    NEXT g
    PRINT s
NEXT r
PRINT _RGB(170, 0, 0); _RGB(85, 85, 255); _RGB(255, 255, 255); _RGB(-5, 300, 128); _RGBA(128, 128, 128, 255)

PRINT "explicit image argument"
PRINT HEX$(_RGB(10, 20, 30, img)); " "; HEX$(_RGBA(10, 20, 30, 40, img)); _RGB(10, 20, 200, 0); _RGBA(200, 200, 0, 9, 0); _RGB(0, 170, 170, _CONSOLE)
_DEST 0
c(0) = _RGB(255, 85, 85): c(1) = _RGB(255, 255, 85, img): c(2) = _RGB32(1, 2, 3)
_DEST _CONSOLE
PRINT c(0); HEX$(c(1)); " "; HEX$(c(2))
SYSTEM
