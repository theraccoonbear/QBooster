' Every key of a pc105 US keyboard with no modifier held, part b: Return, BackSpace, Tab, Escape, F1-F12, Print, Scroll Lock, Pause, the navigation keys, the arrows, the keypad, the shift, control, alt, Super and Menu keys, Caps Lock and Num Lock. For each key, the _KEYHIT codes and INKEY$ characters it gives (after the previous key's release codes), _KEYDOWN of each code pressed while it is held, and the previous key's codes still down; input injected (docs/adr/1055-*.md), a pointer move after each press marks it, a handshake per key.
' window
$CONSOLE
DIM SHARED hits AS STRING, ink AS STRING, downs AS STRING, stuck AS STRING, timedout AS LONG
DIM SHARED cur(15) AS LONG, ncur AS LONG, prev(15) AS LONG, nprev AS LONG
DIM s AS STRING, nm AS STRING, n AS LONG, i AS LONG
'> wait ready
'> down Return
'> move 10 10
'> wait k1
'> up Return
'> down BackSpace
'> move 20 20
'> wait k2
'> up BackSpace
'> down Tab
'> move 10 10
'> wait k3
'> up Tab
'> down Escape
'> move 20 20
'> wait k4
'> up Escape
'> down F1
'> move 10 10
'> wait k5
'> up F1
'> down F2
'> move 20 20
'> wait k6
'> up F2
'> down F3
'> move 10 10
'> wait k7
'> up F3
'> down F4
'> move 20 20
'> wait k8
'> up F4
'> down F5
'> move 10 10
'> wait k9
'> up F5
'> down F6
'> move 20 20
'> wait k10
'> up F6
'> down F7
'> move 10 10
'> wait k11
'> up F7
'> down F8
'> move 20 20
'> wait k12
'> up F8
'> down F9
'> move 10 10
'> wait k13
'> up F9
'> down F10
'> move 20 20
'> wait k14
'> up F10
'> down F11
'> move 10 10
'> wait k15
'> up F11
'> down F12
'> move 20 20
'> wait k16
'> up F12
'> down Print
'> move 10 10
'> wait k17
'> up Print
'> down Scroll_Lock
'> move 20 20
'> wait k18
'> up Scroll_Lock
'> down Pause
'> move 10 10
'> wait k19
'> up Pause
'> down Insert
'> move 20 20
'> wait k20
'> up Insert
'> down Home
'> move 10 10
'> wait k21
'> up Home
'> down Prior
'> move 20 20
'> wait k22
'> up Prior
'> down Delete
'> move 10 10
'> wait k23
'> up Delete
'> down End
'> move 20 20
'> wait k24
'> up End
'> down Next
'> move 10 10
'> wait k25
'> up Next
'> down Left
'> move 20 20
'> wait k26
'> up Left
'> down Right
'> move 10 10
'> wait k27
'> up Right
'> down Up
'> move 20 20
'> wait k28
'> up Up
'> down Down
'> move 10 10
'> wait k29
'> up Down
'> down KP_Divide
'> move 20 20
'> wait k30
'> up KP_Divide
'> down KP_Multiply
'> move 10 10
'> wait k31
'> up KP_Multiply
'> down KP_Subtract
'> move 20 20
'> wait k32
'> up KP_Subtract
'> down KP_Add
'> move 10 10
'> wait k33
'> up KP_Add
'> down KP_Enter
'> move 20 20
'> wait k34
'> up KP_Enter
'> down KP_0
'> move 10 10
'> wait k35
'> up KP_0
'> down KP_1
'> move 20 20
'> wait k36
'> up KP_1
'> down KP_2
'> move 10 10
'> wait k37
'> up KP_2
'> down KP_3
'> move 20 20
'> wait k38
'> up KP_3
'> down KP_4
'> move 10 10
'> wait k39
'> up KP_4
'> down KP_5
'> move 20 20
'> wait k40
'> up KP_5
'> down KP_6
'> move 10 10
'> wait k41
'> up KP_6
'> down KP_7
'> move 20 20
'> wait k42
'> up KP_7
'> down KP_8
'> move 10 10
'> wait k43
'> up KP_8
'> down KP_9
'> move 20 20
'> wait k44
'> up KP_9
'> down KP_Delete
'> move 10 10
'> wait k45
'> up KP_Delete
'> down Shift_L
'> move 20 20
'> wait k46
'> up Shift_L
'> down Shift_R
'> move 10 10
'> wait k47
'> up Shift_R
'> down Control_L
'> move 20 20
'> wait k48
'> up Control_L
'> down Control_R
'> move 10 10
'> wait k49
'> up Control_R
'> down Alt_L
'> move 20 20
'> wait k50
'> up Alt_L
'> down Alt_R
'> move 10 10
'> wait k51
'> up Alt_R
'> down Super_L
'> move 20 20
'> wait k52
'> up Super_L
'> down Super_R
'> move 10 10
'> wait k53
'> up Super_R
'> down Menu
'> move 20 20
'> wait k54
'> up Menu
'> down Caps_Lock
'> move 10 10
'> wait k55
'> up Caps_Lock
'> down Num_Lock
'> move 20 20
'> wait k56
'> up Num_Lock
'> move 10 10
SCREEN _NEWIMAGE(640, 480, 32)
DO WHILE _MOUSEX = -1 AND n < 500: _DELAY 0.01: n = n + 1: LOOP
DO WHILE _MOUSEINPUT: LOOP
OPEN "ready" FOR OUTPUT AS #1: CLOSE #1
RESTORE keys
DO
    READ nm
    IF nm = "" THEN EXIT DO
    i = i + 1
    Collect
    s = s + nm + ":" + hits + " |" + ink + " |" + downs + " |" + stuck + CHR$(10)
    OPEN "k" + LTRIM$(STR$(i)) FOR OUTPUT AS #1: CLOSE #1
LOOP
Collect
s = s + "end:" + hits + " |" + ink + " |" + downs + " |" + stuck + CHR$(10)
_DEST _CONSOLE
PRINT "complete"; timedout = 0; i
PRINT s;
SYSTEM

keys:
DATA Return, BackSpace, Tab, Escape, F1, F2, F3, F4
DATA F5, F6, F7, F8, F9, F10, F11, F12
DATA Print, Scroll_Lock, Pause, Insert, Home, Prior, Delete, End
DATA Next, Left, Right, Up, Down, KP_Divide, KP_Multiply, KP_Subtract
DATA KP_Add, KP_Enter, KP_0, KP_1, KP_2, KP_3, KP_4, KP_5
DATA KP_6, KP_7, KP_8, KP_9, KP_Delete, Shift_L, Shift_R, Control_L
DATA Control_R, Alt_L, Alt_R, Super_L, Super_R, Menu, Caps_Lock, Num_Lock
DATA ""

' Reads _KEYHIT, INKEY$ and the mouse until the pointer move that marks the key has arrived and both key buffers are empty;
' then _KEYDOWN of each code pressed, and the previous key's pressed codes that are still down.
SUB Collect
    DIM k AS LONG, n AS LONG, got AS LONG, c AS STRING, j AS LONG
    hits = "": ink = "": downs = "": stuck = "": ncur = 0
    DO
        k = _KEYHIT
        IF k THEN
            hits = hits + STR$(k)
            IF k > 0 AND ncur < 15 THEN ncur = ncur + 1: cur(ncur) = k
        END IF
        c = INKEY$
        IF LEN(c) = 1 THEN ink = ink + STR$(ASC(c))
        IF LEN(c) = 2 THEN ink = ink + " 0+" + LTRIM$(STR$(ASC(c, 2)))
        DO WHILE _MOUSEINPUT: got = -1: LOOP
        IF k = 0 AND c = "" THEN
            IF got THEN EXIT DO
            _DELAY 0.01
            n = n + 1
            IF n > 300 THEN timedout = timedout + 1: EXIT DO
        END IF
    LOOP
    FOR j = 1 TO ncur
        downs = downs + STR$(_KEYDOWN(cur(j)))
    NEXT
    FOR j = 1 TO nprev
        IF _KEYDOWN(prev(j)) THEN stuck = stuck + STR$(prev(j))
    NEXT
    FOR j = 1 TO ncur
        prev(j) = cur(j)
    NEXT
    nprev = ncur
END SUB
