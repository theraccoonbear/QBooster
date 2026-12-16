' _KEYDOWN while keys are held, for the codes SSS reads: letters in both cases, digits, space, Return, Escape, BackSpace, Tab, `, the arrows, Home, End, Delete, PgUp, PgDn, F1, F11, F12, the shift, control and alt keys; a letter pressed with shift is held as its shifted code; losing the focus releases the modifiers; input injected (docs/adr/1055-*.md) with a handshake per step
' window
$CONSOLE
DIM SHARED s AS STRING, timedout AS LONG
DIM n AS LONG
'> wait ready
'> down a
'> down Left
'> down F11
'> wait s1
'> up a
'> up Left
'> up F11
'> down Shift_R
'> down space
'> down Return
'> wait s2
'> up Return
'> up space
'> down a
'> down 1
'> wait s3
'> up 1
'> up a
'> up Shift_R
'> down Control_L
'> down Alt_L
'> down grave
'> down Tab
'> down BackSpace
'> down Delete
'> down Home
'> down Next
'> down F1
'> down 0
'> wait s4
'> focus out
'> wait s5
'> focus in
'> up grave
'> up Tab
'> up BackSpace
'> up Delete
'> up Home
'> up Next
'> up F1
'> up 0
'> down Control_R
'> down Alt_R
'> down Shift_L
'> down End
'> down Prior
'> down Up
'> down Down
'> down Right
'> down F12
'> down z
'> wait s6
'> up Control_R
'> up Alt_R
'> up Shift_L
'> up End
'> up Prior
'> up Up
'> up Down
'> up Right
'> up F12
'> up z
'> tap Escape
SCREEN _NEWIMAGE(64, 48, 32)
DO WHILE _MOUSEX = -1 AND n < 500: _DELAY 0.01: n = n + 1: LOOP
OPEN "ready" FOR OUTPUT AS #1: CLOSE #1
Snap 34048, "s1"
Snap 13, "s2"
Snap 33, "s3"
Snap 48, "s4"
Snap -100308, "s5"
Snap 90, "s6"
Snap -27, ""
_DEST _CONSOLE
PRINT "complete"; timedout = 0
PRINT s
SYSTEM

codes:
DATA 97,65,122,90,48,49,33,32,13,27
DATA 8,9,96,19200,19712,18432,20480,18176,20224,21248
DATA 18688,20736,15104,34048,34304,100303,100304,100305,100306,100307,100308

' Reads _KEYHIT into s until target arrives, then appends the _KEYDOWN states and creates the handshake file.
SUB Snap (target AS LONG, f AS STRING)
    DIM k AS LONG, n AS LONG, i AS LONG, d AS LONG, t AS STRING
    DO
        k = _KEYHIT
        IF k THEN
            s = s + STR$(k)
        ELSE
            _DELAY 0.01
            n = n + 1
        END IF
    LOOP UNTIL k = target OR n > 1000
    IF n > 1000 THEN timedout = timedout + 1
    RESTORE codes
    FOR i = 1 TO 31
        READ d
        SELECT CASE _KEYDOWN(d)
            CASE -1: t = t + "1"
            CASE 0: t = t + "0"
            CASE ELSE: t = t + "?"
        END SELECT
    NEXT
    s = s + CHR$(10) + t + CHR$(10)
    IF f <> "" THEN OPEN f FOR OUTPUT AS #1: CLOSE #1
END SUB
