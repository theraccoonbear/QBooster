' INPUT and LINE INPUT on a text page: a prompt with ; and with , and none, INPUT ; staying on its line, and the page and the cursor after Enter; input typed into the window (docs/adr/1599-*.md)
' window
$CONSOLE
'> wait ready
'> tap b
'> tap o
'> tap b
'> tap Return
'> tap a
'> tap n
'> tap n
'> tap Return
'> tap c
'> tap y
'> tap Return
'> tap d
'> tap e
'> tap e
'> tap Return
'> tap e
'> tap v
'> tap e
'> tap Return
'> tap f
'> tap a
'> tap y
'> tap Return
'> tap g
'> tap u
'> tap s
'> tap comma
'> tap space
'> tap x
'> tap Return
'> tap h
'> tap a
'> tap l
'> tap Return
'> tap 4
'> tap 2
'> tap Return
DIM SHARED s AS STRING
DIM a AS STRING, n AS LONG
SCREEN 0
Ready "ready"
INPUT "Name"; a
At a
INPUT "Name:", a
At a
INPUT a
At a
INPUT ; "Stay"; a
At a
PRINT "|after"
INPUT ; a
At a
PRINT "|after"
LINE INPUT "Line:"; a
At a
LINE INPUT a
At a
LINE INPUT ; "Stay:"; a
At a
PRINT "|after"
INPUT "Number"; n
At STR$(n)
Rows 1, 12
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
