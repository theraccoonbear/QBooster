' INPUT of several values on a text page: commas, quotes, a comma too many, a letter in a number, fields never reached, Enter alone, and that every target is cleared first; input typed into the window (docs/adr/1599-*.md)
' window
$CONSOLE
'> wait ready
'> tap 1
'> tap comma
'> tap t
'> tap w
'> tap o
'> tap comma
'> tap 3
'> tap period
'> tap 5
'> tap Return
'> down Shift_L
'> tap apostrophe
'> up Shift_L
'> tap a
'> tap comma
'> tap b
'> down Shift_L
'> tap apostrophe
'> up Shift_L
'> tap comma
'> tap 7
'> tap Return
'> down Shift_L
'> tap apostrophe
'> up Shift_L
'> tap q
'> down Shift_L
'> tap apostrophe
'> up Shift_L
'> tap x
'> tap comma
'> tap 8
'> tap Return
'> tap 4
'> tap comma
'> tap 5
'> tap comma
'> tap 6
'> tap Return
'> tap 1
'> tap x
'> tap 2
'> tap y
'> tap Return
'> tap 9
'> tap Return
'> tap Return
'> tap space
'> tap 5
'> tap Return
'> tap a
'> tap b
'> down Shift_L
'> tap apostrophe
'> up Shift_L
'> tap c
'> tap comma
'> tap d
'> tap Return
'> tap minus
'> tap 1
'> tap 2
'> tap comma
'> tap minus
'> tap period
'> tap 5
'> tap Return
DIM SHARED s AS STRING
DIM a AS STRING, b AS STRING, i AS INTEGER, j AS INTEGER, f AS SINGLE
SCREEN 0
Ready "ready"
INPUT i, a, f
At STR$(i) + "[" + a + "]" + STR$(f)
INPUT a, i
At "[" + a + "]" + STR$(i)
INPUT a, i
At "[" + a + "]" + STR$(i)
INPUT "Two"; i, j
At STR$(i) + STR$(j)
INPUT i
At STR$(i)
i = 11: j = 12: a = "old"
INPUT i, j, a
At STR$(i) + STR$(j) + "[" + a + "]"
i = 11: a = "old"
INPUT i, a
At STR$(i) + "[" + a + "]"
INPUT i
At STR$(i)
INPUT a, b
At "[" + a + "][" + b + "]"
INPUT i, f
At STR$(i) + STR$(f)
Rows 1, 11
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
