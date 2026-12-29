' INPUT on the last rows of a text page: Enter scrolls it, a text that goes on in a new row scrolls it, and Backspace brings the rows back; in VIEW PRINT too, and with the colours of COLOR; input typed into the window (docs/adr/1599-*.md)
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
'> tap m
'> tap n
'> tap BackSpace
'> tap BackSpace
'> tap BackSpace
'> tap BackSpace
'> tap BackSpace
'> tap Return
'> tap a
'> tap b
'> tap c
'> tap BackSpace
'> tap d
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
'> tap m
'> tap n
'> tap o
'> tap p
'> tap q
'> tap r
'> tap s
'> tap t
'> tap u
'> tap v
'> tap w
'> tap x
'> tap y
'> tap z
'> tap a
'> tap b
'> tap c
'> tap d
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
'> tap m
'> tap n
'> tap o
'> tap p
'> tap q
'> tap r
'> tap s
'> tap t
'> tap u
'> tap v
'> tap w
'> tap x
'> tap y
'> tap z
'> tap a
'> tap b
'> tap c
'> tap d
'> tap BackSpace
'> tap BackSpace
'> tap BackSpace
'> tap BackSpace
'> tap BackSpace
'> tap BackSpace
'> tap Return
'> tap a
'> tap b
'> tap Return
DIM SHARED s AS STRING
DIM a AS STRING
SCREEN _NEWIMAGE(20, 9, 0)
Ready "ready"
Fill
LOCATE 8, 1
LINE INPUT "eight:   "; a
At a: Rows 1, 9
Fill
LOCATE 8, 1
LINE INPUT "eight:   "; a
At a: Rows 1, 9
Fill
LOCATE 9, 1
INPUT "nine"; a
At a: Rows 1, 9
Fill
VIEW PRINT 3 TO 5
COLOR 14, 1
LOCATE 5, 3
LINE INPUT a
At a: Rows 1, 9: Colours
VIEW PRINT 1 TO 8
COLOR 7, 0
Fill
VIEW PRINT 3 TO 5
COLOR 12, 2
LOCATE 5, 3
LINE INPUT a
At a: Rows 1, 9: Colours
LOCATE 4, 6
COLOR 10, 4
INPUT ; "V"; a
At a: Rows 1, 9: Colours
_DEST _CONSOLE
PRINT s
SYSTEM

SUB Fill
    DIM i AS LONG
    CLS
    FOR i = 1 TO 8
        LOCATE i, 1
        PRINT "row"; i; "......";
    NEXT
END SUB

' The attribute of the columns 1 to 6 of the rows 2 to 6.
SUB Colours
    DIM y AS LONG, x AS LONG
    FOR y = 2 TO 6
        s = s + "col" + STR$(y)
        FOR x = 1 TO 6: s = s + STR$(SCREEN(y, x, 1)): NEXT
        s = s + CHR$(10)
    NEXT
END SUB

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
