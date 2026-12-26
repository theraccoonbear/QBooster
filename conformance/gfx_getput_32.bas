' GET and PUT with coordinates on a 32-bit image: the array layout (width in pixels), every PUT verb (PRESET inverts all 32 bits), no blending, _CLIP, colour left out, off-image colour, SINGLE and _BYTE arrays, a text destination and source (error 5)
$CONSOLE:ONLY
DIM a(60) AS LONG, s(20) AS SINGLE, b(80) AS _BYTE
ON ERROR GOTO handler
img& = _NEWIMAGE(10, 6, 32)
_DEST img&: _SOURCE img&
PSET (0, 0), &HFF102030: PSET (1, 0), &H80405060: PSET (2, 1), &H00FFFFFF
GET (0, 0)-(2, 1), a
_DEST _CONSOLE
PRINT "long:";
FOR i = 0 TO 6: PRINT " "; HEX$(a(i));: NEXT: PRINT
_DEST img&
LINE (0, 0)-(9, 5), &HFF0000FF, BF
PUT (5, 2), a, PSET
_DEST _CONSOLE: PRINT "PSET": show img&: _DEST img&
PUT (5, 2), a, PRESET
_DEST _CONSOLE: PRINT "PRESET": show img&: _DEST img&
PUT (5, 2), a, AND
_DEST _CONSOLE: PRINT "AND": show img&: _DEST img&
PUT (5, 2), a, OR
_DEST _CONSOLE: PRINT "OR": show img&: _DEST img&
PUT (5, 2), a
_DEST _CONSOLE: PRINT "default (XOR)": show img&: _DEST img&
PUT (5, 2), a, XOR
_DEST _CONSOLE: PRINT "XOR": show img&: _DEST img&
LINE (0, 0)-(9, 5), &HFF0000FF, BF
PUT (8, 4), a, _CLIP PSET, &HFF102030
_DEST _CONSOLE: PRINT "_CLIP PSET, colour left out": show img&: _DEST img&
GET (8, 4)-(10, 6), a(20), &H12345678
_DEST _CONSOLE
PRINT "off image:";
FOR i = 20 TO 30: PRINT " "; HEX$(a(i));: NEXT: PRINT
_DEST img&
GET (0, 0)-(1, 0), s
GET (0, 0)-(1, 0), b
_DEST _CONSOLE
PRINT "byte:";
FOR i = 0 TO 11: PRINT " "; HEX$(b(i));: NEXT: PRINT
_DEST img&
LINE (0, 0)-(9, 5), 0, BF
PUT (3, 3), s, PSET
PUT (3, 4), b, PSET
_DEST _CONSOLE: PRINT "from SINGLE and _BYTE": show img&
PRINT "text destination"
PUT (0, 0), a
PRINT "text source"
_SOURCE _CONSOLE
GET (0, 0)-(1, 1), a
PRINT "too small"
DIM t(1) AS LONG
_SOURCE img&
GET (0, 0)-(1, 1), t
SYSTEM

handler:
_DEST _CONSOLE
PRINT "error"; ERR
RESUME NEXT

SUB show (h&)
    s& = _SOURCE
    _SOURCE h&
    FOR y = 0 TO 5
        FOR x = 0 TO 9: PRINT " "; RIGHT$("0000000" + HEX$(POINT(x, y)), 8);: NEXT
        PRINT
    NEXT
    _SOURCE s&
END SUB
