' INPUT while another page is shown: pages of SCREEN 0 and of SCREEN 7 flipped after it, PCOPY; on a 32-bit image that is not shown with each _PRINTMODE over a drawing, and shown afterwards; Backspace draws the page INPUT is on again and no other; input typed into the window (docs/adr/1599-*.md)
' window
$CONSOLE
'> wait ready
'> tap o
'> tap n
'> tap e
'> tap BackSpace
'> tap BackSpace
'> tap BackSpace
'> tap t
'> tap w
'> tap o
'> tap Return
'> tap z
'> tap e
'> tap r
'> tap o
'> tap Return
'> tap g
'> tap f
'> tap x
'> tap x
'> tap BackSpace
'> tap Return
'> tap s
'> tap h
'> tap o
'> tap w
'> tap n
'> tap Return
'> tap f
'> tap i
'> tap l
'> tap l
'> tap BackSpace
'> tap BackSpace
'> tap n
'> tap e
'> tap Return
'> tap k
'> tap e
'> tap e
'> tap p
'> tap BackSpace
'> tap BackSpace
'> tap y
'> tap s
'> tap Return
'> tap o
'> tap n
'> tap l
'> tap y
'> tap BackSpace
'> tap BackSpace
'> tap c
'> tap e
'> tap Return
'> tap l
'> tap a
'> tap s
'> tap t
'> tap Return
DIM SHARED s AS STRING
DIM a AS STRING, i AS LONG, k AS LONG
SCREEN 0, , 1, 0
PRINT "page one"
OPEN "ready" FOR OUTPUT AS #1: CLOSE #1
INPUT "P1"; a
Look "text page 1 " + a, 1, 3
SCREEN 0, , 0, 1
Look "text page 0, 1 shown", 1, 2
INPUT "P0"; a
Look "text page 0 " + a, 1, 3
PCOPY 0, 2
SCREEN 0, , 2, 2
Look "text page 2, a copy", 1, 3
SCREEN 7, , 1, 0
CIRCLE (60, 30), 25, 12
INPUT "G1"; a
Look "graphics page 1 " + a, 0, 0
SCREEN 7, , 0, 1
Look "graphics page 0", 0, 0
SCREEN 7, , 1, 1
INPUT "G1"; a
Look "graphics page 1, shown " + a, 0, 0
SCREEN _NEWIMAGE(160, 100, 32)
i = _NEWIMAGE(120, 64, 32)
_DEST i
_SOURCE i
COLOR _RGB32(255, 255, 0), _RGB32(0, 0, 160)
FOR k = 1 TO 3
    SELECT CASE k
        CASE 1: _PRINTMODE _FILLBACKGROUND
        CASE 2: _PRINTMODE _KEEPBACKGROUND
        CASE 3: _PRINTMODE _ONLYBACKGROUND
    END SELECT
    LINE (0, 0)-(119, 63), _RGB32(0, 120, 0), BF
    LINE (0, 0)-(119, 63), _RGB32(255, 0, 0)
    LOCATE 2, 3
    INPUT "H"; a
    Look "hidden image, mode" + STR$(_PRINTMODE) + " " + a, 0, 0
NEXT
SCREEN i
INPUT "H"; a
Look "the image shown " + a, 0, 0
_DEST _CONSOLE
PRINT s
SYSTEM

' The text of the rows a to b, or of an image without text a sum over its pixels.
SUB Look (t AS STRING, a AS LONG, b AS LONG)
    DIM x AS LONG, y AS LONG, w AS STRING, h AS _UNSIGNED _INTEGER64
    s = s + t + ": at" + STR$(CSRLIN) + STR$(POS(0))
    IF _PIXELSIZE(_SOURCE) THEN
        FOR y = 0 TO _HEIGHT(_SOURCE) - 1
            FOR x = 0 TO _WIDTH(_SOURCE) - 1
                h = (h * 31 + POINT(x, y)) MOD 4294967291
            NEXT
        NEXT
        s = s + " sum" + STR$(h) + CHR$(10)
    ELSE
        s = s + CHR$(10)
        FOR y = a TO b
            w = ""
            FOR x = 1 TO _WIDTH(_SOURCE): w = w + CHR$(SCREEN(y, x)): NEXT
            s = s + "  " + STR$(y) + " [" + RTRIM$(w) + "]" + CHR$(10)
        NEXT
    END IF
END SUB
