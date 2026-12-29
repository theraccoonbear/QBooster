' INPUT of every numeric type on a text page: the keys a type does not take are printed and taken back at once; input typed into the window (docs/adr/1599-*.md)
' window
$CONSOLE
'> wait ready
'> tap 3
'> tap 2
'> tap 7
'> tap 6
'> tap 8
'> tap Return
'> tap minus
'> tap 3
'> tap 2
'> tap 7
'> tap 6
'> tap 9
'> tap Return
'> down Shift_L
'> tap 7
'> up Shift_L
'> tap h
'> tap f
'> tap f
'> tap Return
'> tap 2
'> tap 1
'> tap 4
'> tap 7
'> tap 4
'> tap 8
'> tap 3
'> tap 6
'> tap 4
'> tap 8
'> tap Return
'> tap 7
'> tap 0
'> tap 0
'> tap 0
'> tap 0
'> tap Return
'> tap 4
'> tap 2
'> tap 9
'> tap 4
'> tap 9
'> tap 6
'> tap 7
'> tap 2
'> tap 9
'> tap 6
'> tap Return
'> tap 3
'> tap 0
'> tap 0
'> tap Return
'> tap minus
'> tap 1
'> tap 2
'> tap 9
'> tap Return
'> tap 9
'> tap 2
'> tap 2
'> tap 3
'> tap 3
'> tap 7
'> tap 2
'> tap 0
'> tap 3
'> tap 6
'> tap 8
'> tap 5
'> tap 4
'> tap 7
'> tap 7
'> tap 5
'> tap 8
'> tap 0
'> tap 8
'> tap Return
'> tap 1
'> tap period
'> tap 5
'> tap e
'> tap 3
'> tap Return
'> tap 1
'> tap period
'> tap 2
'> tap 3
'> tap 4
'> tap 5
'> tap 6
'> tap 7
'> tap 8
'> tap 9
'> tap Return
'> tap 1
'> tap d
'> tap 5
'> tap Return
'> tap 2
'> tap period
'> tap 5
'> tap d
'> tap minus
'> tap 3
'> tap Return
'> tap 1
'> tap period
'> tap 2
'> tap 5
'> tap Return
'> tap 0
'> tap 0
'> tap 7
'> tap Return
'> tap minus
'> tap minus
'> tap 5
'> tap Return
DIM SHARED s AS STRING
DIM i AS INTEGER, l AS LONG, ui AS _UNSIGNED INTEGER, ul AS _UNSIGNED LONG, b AS _BYTE, ub AS _UNSIGNED _BYTE
DIM q AS _INTEGER64, f AS SINGLE, d AS DOUBLE, e AS _FLOAT
SCREEN 0
Ready "ready"
INPUT i: At STR$(i)
INPUT i: At STR$(i)
INPUT i: At STR$(i)
INPUT l: At STR$(l)
INPUT ui: At STR$(ui)
INPUT ul: At STR$(ul)
INPUT ub: At STR$(ub)
INPUT b: At STR$(b)
INPUT q: At STR$(q)
INPUT f: At STR$(f)
INPUT f: At STR$(f)
INPUT f: At STR$(f)
INPUT d: At STR$(d)
INPUT e: At STR$(CSNG(e))
INPUT i: At STR$(i)
INPUT i: At STR$(i)
Rows 1, 17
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
