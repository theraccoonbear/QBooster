' INPUT past the last column of a text page: the text goes on in the next row, Backspace comes back over the edge, and a key after a Backspace at the last column; input typed into the window (docs/adr/1599-*.md)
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
'> tap Return
'> tap a
'> tap b
'> tap c
'> tap d
'> tap e
'> tap f
'> tap g
'> tap h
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
'> tap BackSpace
'> tap BackSpace
'> tap BackSpace
'> tap BackSpace
'> tap x
'> tap y
'> tap z
'> tap Return
'> tap a
'> tap b
'> tap c
'> tap d
'> tap e
'> tap f
'> tap g
'> tap BackSpace
'> tap z
'> tap Return
'> tap a
'> tap b
'> tap c
'> tap d
'> tap e
'> tap f
'> tap g
'> tap BackSpace
'> tap BackSpace
'> tap z
'> tap Return
'> tap a
'> tap b
'> tap c
'> tap d
'> tap e
'> tap f
'> tap g
'> tap h
'> tap BackSpace
'> tap BackSpace
'> tap z
'> tap z
'> tap Return
'> tap a
'> tap b
'> tap c
'> tap d
'> tap e
'> tap f
'> tap g
'> tap Return
DIM SHARED s AS STRING
DIM a AS STRING, i AS LONG
SCREEN _NEWIMAGE(20, 22, 0)
Ready "ready"
FOR i = 1 TO 7
    PRINT "row"; i
    LINE INPUT "twelve chars:"; a
    At a
NEXT
Rows 1, 21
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
