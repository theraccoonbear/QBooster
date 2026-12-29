' INPUT with other widths and fonts: WIDTH 40 and WIDTH 80, 50 on the text page, its fonts of 8 and 14 rows, SCREEN 8 (font 8) and 9 (font 14), and _FONT 8, 14 and 16 on a 32-bit image; text past the last column, Backspace over the wrap, Enter on the last row; input typed into the window (docs/adr/1599-*.md)
' window
$CONSOLE
'> wait ready
'> tap a
'> tap b
'> tap c
'> tap d
'> tap e
'> tap f
'> tap g
'> tap h
'> tap i
'> tap j
'> tap k
'> tap l
'> tap m
'> tap n
'> tap o
'> tap BackSpace
'> tap BackSpace
'> tap BackSpace
'> tap x
'> tap y
'> tap Return
'> tap f
'> tap i
'> tap f
'> tap t
'> tap y
'> tap BackSpace
'> tap BackSpace
'> tap e
'> tap d
'> tap Return
'> tap e
'> tap i
'> tap g
'> tap h
'> tap t
'> tap Return
'> tap f
'> tap o
'> tap u
'> tap r
'> tap t
'> tap e
'> tap e
'> tap n
'> tap BackSpace
'> tap Return
'> tap c
'> tap g
'> tap a
'> tap BackSpace
'> tap BackSpace
'> tap o
'> tap l
'> tap Return
'> tap e
'> tap g
'> tap a
'> tap BackSpace
'> tap BackSpace
'> tap n
'> tap d
'> tap Return
'> tap s
'> tap m
'> tap a
'> tap l
'> tap l
'> tap BackSpace
'> tap BackSpace
'> tap BackSpace
'> tap o
'> tap k
'> tap Return
'> tap m
'> tap i
'> tap d
'> tap d
'> tap l
'> tap e
'> tap BackSpace
'> tap BackSpace
'> tap BackSpace
'> tap s
'> tap t
'> tap Return
'> tap l
'> tap a
'> tap r
'> tap g
'> tap e
'> tap BackSpace
'> tap BackSpace
'> tap BackSpace
'> tap n
'> tap d
'> tap Return
DIM SHARED s AS STRING
DIM a AS STRING, i AS LONG
SCREEN 0
WIDTH 40
OPEN "ready" FOR OUTPUT AS #1: CLOSE #1
LOCATE 3, 30
INPUT "W40"; a
Look "width 40 " + a, 3, 5
WIDTH 80, 50
FOR i = 1 TO 48: PRINT "row"; i: NEXT
LOCATE 50, 70
INPUT "W50"; a
Look "width 80, 50 " + a, 47, 50
WIDTH 80, 25
_FONT 8
INPUT "F8"; a
Look "font 8 " + a, 1, 2
_FONT 14
INPUT "F14"; a
Look "font 14 " + a, 1, 3
SCREEN 8
LINE (0, 0)-(200, 60), 4
INPUT "S8"; a
Look "screen 8 " + a, 0, 0
SCREEN 9
LINE (0, 0)-(200, 60), 4
INPUT "S9"; a
Look "screen 9 " + a, 0, 0
SCREEN _NEWIMAGE(120, 70, 32)
FOR i = 1 TO 3
    SELECT CASE i
        CASE 1: _FONT 8
        CASE 2: _FONT 14
        CASE 3: _FONT 16
    END SELECT
    CLS
    LINE (0, 0)-(119, 69), _RGB32(255, 0, 0)
    LOCATE _HEIGHT \ _FONTHEIGHT, 8
    INPUT "I"; a
    Look "image" + STR$(_FONT) + " " + a, 0, 0
NEXT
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
