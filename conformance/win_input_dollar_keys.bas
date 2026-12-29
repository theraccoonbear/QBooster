' INPUT$(n) from the keyboard: letters, Enter, Backspace, Tab, Escape and control characters are one character each; of a cursor or F key only CHR$(0) is taken, as one character; INKEY$ gives what is left; nothing is printed and the cursor stays; input typed into the window (docs/adr/1599-*.md)
' window
$CONSOLE
'> wait ready
'> tap a
'> tap space
'> down Shift_L
'> tap b
'> up Shift_L
'> tap Return
'> tap BackSpace
'> tap Tab
'> tap Escape
'> down Control_L
'> tap a
'> tap g
'> tap z
'> up Control_L
'> tap q
'> tap Left
'> tap r
'> tap F1
'> tap F12
'> down Alt_L
'> tap x
'> up Alt_L
'> tap Delete
'> tap Up
'> tap s
'> tap t
'> tap u
'> tap v
'> wait rest
'> tap w
'> tap Right
'> tap x
DIM SHARED s AS STRING
DIM k AS STRING, n AS LONG
SCREEN 0
PRINT "page";
LOCATE 3, 7
OPEN "ready" FOR OUTPUT AS #1: CLOSE #1
Codes INPUT$(1)
Codes INPUT$(2)
Codes INPUT$(7)
Codes INPUT$(3)
Codes INPUT$(4)
Codes INPUT$(1)
Codes INPUT$(4)
OPEN "rest" FOR OUTPUT AS #1: CLOSE #1
Codes INPUT$(1)
n = 0
DO
    k = INKEY$
    IF LEN(k) THEN Codes k: n = n + 1
    _LIMIT 100
LOOP UNTIL n = 2
s = s + "at" + STR$(CSRLIN) + STR$(POS(0)) + " row" + STR$(SCREEN(1, 1)) + STR$(SCREEN(1, 5)) + STR$(SCREEN(3, 7)) + " inkey" + STR$(LEN(INKEY$)) + CHR$(10)
_DEST _CONSOLE
PRINT s
SYSTEM

SUB Codes (t AS STRING)
    DIM i AS LONG
    s = s + "len" + STR$(LEN(t)) + ":"
    FOR i = 1 TO LEN(t): s = s + STR$(ASC(t, i)): NEXT
    s = s + CHR$(10)
END SUB
