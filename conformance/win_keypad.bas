' The keypad with Num Lock off and on, with shift and control, the Num Lock key itself, and Insert: _KEYHIT codes, then for a press = the INKEY$ characters and the insert mode _KEYDOWN(200012) after it; Insert toggles insert mode only with no modifier held; input injected (docs/adr/1055-*.md), read until the release of Escape
' window
'> wait ready
'> tap KP_0
'> tap KP_1
'> tap KP_2
'> tap KP_3
'> tap KP_4
'> tap KP_5
'> tap KP_6
'> tap KP_7
'> tap KP_8
'> tap KP_9
'> tap KP_Delete
'> tap KP_Divide
'> tap KP_Multiply
'> tap KP_Subtract
'> tap KP_Add
'> tap KP_Enter
'> tap Num_Lock
'> tap KP_0
'> tap KP_1
'> tap KP_5
'> tap KP_9
'> tap KP_Delete
'> tap KP_Divide
'> tap KP_Enter
'> down Shift_L
'> tap KP_7
'> tap KP_Delete
'> up Shift_L
'> down Control_L
'> tap KP_7
'> tap KP_Add
'> up Control_L
'> tap Num_Lock
'> tap Insert
'> tap Insert
'> tap KP_0
'> down Shift_L
'> tap Insert
'> up Shift_L
'> down Control_L
'> tap Insert
'> up Control_L
'> down Alt_L
'> tap Insert
'> up Alt_L
'> down Insert
'> down a
'> up a
'> up Insert
'> tap Escape
$CONSOLE
DIM k AS LONG, n AS LONG, c AS LONG, s AS STRING, t AS STRING, i AS LONG
SCREEN _NEWIMAGE(64, 48, 32)
DO WHILE _MOUSEX = -1 AND n < 500: _DELAY 0.01: n = n + 1: LOOP
OPEN "ready" FOR OUTPUT AS #1: CLOSE #1
n = 0
DO
    k = _KEYHIT
    IF k THEN
        s = s + STR$(k)
        IF k > 0 THEN
            t = INKEY$
            s = s + "="
            FOR i = 1 TO LEN(t): s = s + LTRIM$(STR$(ASC(t, i))) + ",": NEXT
            s = s + LTRIM$(STR$(_KEYDOWN(200012)))
        END IF
        c = c + 1
        IF c MOD 8 = 0 THEN s = s + CHR$(10)
    ELSE
        _DELAY 0.01
        n = n + 1
    END IF
LOOP UNTIL k = -27 OR n > 1000
_DEST _CONSOLE
PRINT "complete"; n <= 1000; c
PRINT s
SYSTEM
