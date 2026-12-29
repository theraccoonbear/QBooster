' LINE INPUT on a text page: commas, quotes and spaces are kept, Backspace and Enter alone; into a STRING and a STRING * n, which INPUT fills too; input typed into the window (docs/adr/1599-*.md)
' window
$CONSOLE
'> wait ready
'> tap space
'> tap space
'> tap a
'> tap comma
'> tap space
'> down Shift_L
'> tap apostrophe
'> up Shift_L
'> tap b
'> down Shift_L
'> tap apostrophe
'> up Shift_L
'> tap comma
'> tap space
'> tap c
'> tap space
'> tap space
'> tap Return
'> tap Return
'> down Shift_L
'> tap apostrophe
'> up Shift_L
'> tap x
'> down Shift_L
'> tap apostrophe
'> up Shift_L
'> tap y
'> down Shift_L
'> tap apostrophe
'> up Shift_L
'> tap Return
'> tap a
'> tap b
'> tap BackSpace
'> tap BackSpace
'> tap BackSpace
'> tap c
'> tap d
'> tap Return
'> tap h
'> tap e
'> tap l
'> tap l
'> tap o
'> tap space
'> tap w
'> tap o
'> tap r
'> tap l
'> tap d
'> tap Return
'> tap h
'> tap i
'> tap Return
'> tap t
'> tap o
'> tap o
'> tap l
'> tap o
'> tap n
'> tap g
'> tap Return
'> tap a
'> tap comma
'> tap b
'> tap Return
DIM SHARED s AS STRING
TYPE rec
    x AS LONG
    z AS STRING * 4
END TYPE
DIM a AS STRING, f AS STRING * 5, r AS rec, v(3) AS STRING
SCREEN 0
Ready "ready"
LINE INPUT "> "; a: At "[" + a + "]"
a = "old"
LINE INPUT "> "; a: At "[" + a + "]"
LINE INPUT "> ", a: At "[" + a + "]"
LINE INPUT a: At "[" + a + "]"
LINE INPUT f: At "[" + f + "]"
INPUT f: At "[" + f + "]"
INPUT r.z: At "[" + r.z + "]"
INPUT v(1), v(3): At "[" + v(1) + "][" + v(3) + "]"
Rows 1, 9
_DEST _CONSOLE
PRINT s
SYSTEM

' The cursor after a statement, and what it stored.
SUB At (t AS STRING)
    s = s + "at" + STR$(CSRLIN) + STR$(POS(0)) + " " + t + CHR$(10)
END SUB

' The rows a to b of the screen, a control character as <n>.
SUB Rows (a AS LONG, b AS LONG)
    DIM y AS LONG, x AS LONG, c AS LONG, w AS STRING
    FOR y = a TO b
        w = ""
        FOR x = 1 TO _WIDTH(0)
            c = SCREEN(y, x)
            IF c < 32 THEN w = w + "<" + LTRIM$(STR$(c)) + ">" ELSE w = w + CHR$(c)
        NEXT
        s = s + "row" + STR$(y) + " [" + RTRIM$(w) + "]" + CHR$(10)
    NEXT
END SUB

SUB Ready (f AS STRING)
    OPEN f FOR OUTPUT AS #1: CLOSE #1
END SUB
