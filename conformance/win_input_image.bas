' INPUT and LINE INPUT on graphics images: SCREEN 12, 13, 7, a 256-colour and a 32-bit one; the pixels after Enter (the cursor block leaves none behind), Backspace over a drawing, text past the last column and at the bottom, _PRINTMODE _KEEPBACKGROUND, colours with alpha; input typed into the window (docs/adr/1599-*.md)
' window
$CONSOLE
'> wait ready
'> tap b
'> tap o
'> tap b
'> tap Return
'> tap 1
'> tap 2
'> tap x
'> tap 3
'> tap BackSpace
'> tap q
'> tap Return
'> tap a
'> tap b
'> tap BackSpace
'> tap BackSpace
'> tap c
'> tap Return
'> tap b
'> tap o
'> tap b
'> tap Return
'> tap 1
'> tap 2
'> tap x
'> tap 3
'> tap BackSpace
'> tap q
'> tap Return
'> tap a
'> tap b
'> tap BackSpace
'> tap BackSpace
'> tap c
'> tap Return
'> tap b
'> tap o
'> tap b
'> tap Return
'> tap 1
'> tap 2
'> tap x
'> tap 3
'> tap BackSpace
'> tap q
'> tap Return
'> tap a
'> tap b
'> tap BackSpace
'> tap BackSpace
'> tap c
'> tap Return
'> tap b
'> tap o
'> tap b
'> tap Return
'> tap 1
'> tap 2
'> tap x
'> tap 3
'> tap BackSpace
'> tap q
'> tap Return
'> tap a
'> tap b
'> tap BackSpace
'> tap BackSpace
'> tap c
'> tap Return
'> tap b
'> tap o
'> tap b
'> tap Return
'> tap 1
'> tap 2
'> tap x
'> tap 3
'> tap BackSpace
'> tap q
'> tap Return
'> tap a
'> tap b
'> tap BackSpace
'> tap BackSpace
'> tap c
'> tap Return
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
'> tap Return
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
'> tap BackSpace
'> tap BackSpace
'> tap BackSpace
'> tap BackSpace
'> tap Return
'> tap a
'> tap b
'> tap c
'> tap BackSpace
'> tap BackSpace
'> tap Return
'> tap w
'> tap x
'> tap y
'> tap z
'> tap BackSpace
'> tap BackSpace
'> tap Return
DIM SHARED s AS STRING
DIM k AS LONG
Ready "ready"
FOR k = 1 TO 5
    SELECT CASE k
        CASE 1: SCREEN 12
        CASE 2: SCREEN 13
        CASE 3: SCREEN 7
        CASE 4: SCREEN _NEWIMAGE(200, 120, 256)
        CASE 5: SCREEN _NEWIMAGE(200, 120, 32)
    END SELECT
    IF k = 5 THEN COLOR _RGB32(255, 200, 100), _RGB32(0, 0, 80) ELSE COLOR 10
    CIRCLE (60, 30), 25
    LINE (0, 0)-(150, 70)
    Ask "kind" + STR$(k)
NEXT
' rows and columns at the edges
CLS
LINE (0, 0)-(199, 119)
LOCATE 7, 14
LINE INPUT a$
Look "last row " + a$
CLS
LINE (0, 0)-(199, 119), _RGB32(255, 0, 0)
LOCATE 7, 14
LINE INPUT a$
Look "last row, Backspace " + a$
_PRINTMODE _KEEPBACKGROUND
LINE (0, 0)-(199, 119), _RGB32(0, 255, 0), BF
LINE (0, 0)-(199, 119), _RGB32(255, 0, 0)
LOCATE 3, 3
INPUT "keep"; a$
Look "keep " + a$
_PRINTMODE _FILLBACKGROUND
COLOR _RGBA32(255, 255, 255, 100), _RGBA32(0, 0, 255, 60)
INPUT "alpha"; a$
Look "alpha " + a$
_DEST _CONSOLE
PRINT s
SYSTEM

SUB Ask (t AS STRING)
    DIM a AS STRING, n AS INTEGER
    INPUT "Name"; a
    Look t + " " + a
    INPUT "Number", n
    Look t + STR$(n)
    LINE INPUT ; "Line:"; a
    Look t + " " + a
END SUB

' The cursor and a sum over the pixels.
SUB Look (t AS STRING)
    DIM x AS LONG, y AS LONG, h AS _UNSIGNED _INTEGER64, n AS LONG
    FOR y = 0 TO _HEIGHT(0) - 1
        FOR x = 0 TO _WIDTH(0) - 1
            h = (h * 31 + POINT(x, y)) MOD 4294967291
            IF POINT(x, y) <> POINT(0, _HEIGHT(0) - 1) THEN n = n + 1
        NEXT
    NEXT
    s = s + t + ": at" + STR$(CSRLIN) + STR$(POS(0)) + " pixels" + STR$(n) + " sum" + STR$(h) + CHR$(10)
END SUB

SUB Ready (f AS STRING)
    OPEN f FOR OUTPUT AS #1: CLOSE #1
END SUB
