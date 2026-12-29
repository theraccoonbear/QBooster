' The keys INPUT takes on a text page: Backspace, also with nothing typed; the cursor keys, Home, End, Delete, Insert and the F keys do nothing; Tab types spaces up to a multiple of 8; Escape and control characters are typed as characters, 10 to 12 and 28 to 31 are not; input typed into the window (docs/adr/1599-*.md)
' window
$CONSOLE
'> wait ready
'> tap a
'> tap b
'> tap c
'> tap BackSpace
'> tap BackSpace
'> tap x
'> tap Return
'> tap BackSpace
'> tap BackSpace
'> tap BackSpace
'> tap o
'> tap k
'> tap Return
'> tap a
'> tap b
'> tap c
'> tap Left
'> tap Left
'> tap x
'> tap Home
'> tap y
'> tap End
'> tap Right
'> tap z
'> tap Delete
'> tap Insert
'> tap Up
'> tap Down
'> tap Prior
'> tap Next
'> tap w
'> tap Return
'> tap q
'> tap F1
'> tap F5
'> tap F12
'> down Alt_L
'> tap a
'> up Alt_L
'> tap r
'> tap Return
'> tap a
'> tap b
'> tap Tab
'> tap c
'> tap Tab
'> tap d
'> tap Return
'> tap Tab
'> tap BackSpace
'> tap BackSpace
'> tap e
'> tap Return
'> tap a
'> tap Escape
'> tap b
'> tap Return
'> down Control_L
'> tap a
'> tap b
'> tap j
'> tap k
'> tap l
'> tap z
'> tap backslash
'> tap bracketright
'> up Control_L
'> tap c
'> tap Return
'> tap 1
'> tap Tab
'> tap 2
'> tap Return
DIM SHARED s AS STRING
DIM a AS STRING, i AS INTEGER
SCREEN 0
Ready "ready"
INPUT a: Codes a
INPUT a: Codes a
INPUT a: Codes a
INPUT a: Codes a
INPUT a: Codes a
INPUT a: Codes a
INPUT a: Codes a
INPUT a: Codes a
INPUT i: Codes STR$(i)
Rows 1, 10
_DEST _CONSOLE
PRINT s
SYSTEM

SUB Codes (t AS STRING)
    DIM i AS LONG
    s = s + "at" + STR$(CSRLIN) + STR$(POS(0)) + " codes"
    FOR i = 1 TO LEN(t): s = s + STR$(ASC(t, i)): NEXT
    s = s + CHR$(10)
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
