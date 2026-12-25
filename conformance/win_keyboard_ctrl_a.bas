' Every key of a pc105 US keyboard with the left control key held, part a: the main block: letters, digits, punctuation, the key left of z and space. For each key, the _KEYHIT codes and INKEY$ characters it gives (after the previous key's release codes), _KEYDOWN of each code pressed while it is held, and the previous key's codes still down; input injected (docs/adr/1055-*.md), a pointer move after each press marks it, a handshake per key.
' window
$CONSOLE
DIM SHARED hits AS STRING, ink AS STRING, downs AS STRING, stuck AS STRING, timedout AS LONG
DIM SHARED cur(15) AS LONG, ncur AS LONG, prev(15) AS LONG, nprev AS LONG
DIM s AS STRING, nm AS STRING, n AS LONG, i AS LONG
'> wait ready
'> down Control_L
'> down a
'> move 10 10
'> wait k1
'> up a
'> down b
'> move 20 20
'> wait k2
'> up b
'> down c
'> move 10 10
'> wait k3
'> up c
'> down d
'> move 20 20
'> wait k4
'> up d
'> down e
'> move 10 10
'> wait k5
'> up e
'> down f
'> move 20 20
'> wait k6
'> up f
'> down g
'> move 10 10
'> wait k7
'> up g
'> down h
'> move 20 20
'> wait k8
'> up h
'> down i
'> move 10 10
'> wait k9
'> up i
'> down j
'> move 20 20
'> wait k10
'> up j
'> down k
'> move 10 10
'> wait k11
'> up k
'> down l
'> move 20 20
'> wait k12
'> up l
'> down m
'> move 10 10
'> wait k13
'> up m
'> down n
'> move 20 20
'> wait k14
'> up n
'> down o
'> move 10 10
'> wait k15
'> up o
'> down p
'> move 20 20
'> wait k16
'> up p
'> down q
'> move 10 10
'> wait k17
'> up q
'> down r
'> move 20 20
'> wait k18
'> up r
'> down s
'> move 10 10
'> wait k19
'> up s
'> down t
'> move 20 20
'> wait k20
'> up t
'> down u
'> move 10 10
'> wait k21
'> up u
'> down v
'> move 20 20
'> wait k22
'> up v
'> down w
'> move 10 10
'> wait k23
'> up w
'> down x
'> move 20 20
'> wait k24
'> up x
'> down y
'> move 10 10
'> wait k25
'> up y
'> down z
'> move 20 20
'> wait k26
'> up z
'> down 1
'> move 10 10
'> wait k27
'> up 1
'> down 2
'> move 20 20
'> wait k28
'> up 2
'> down 3
'> move 10 10
'> wait k29
'> up 3
'> down 4
'> move 20 20
'> wait k30
'> up 4
'> down 5
'> move 10 10
'> wait k31
'> up 5
'> down 6
'> move 20 20
'> wait k32
'> up 6
'> down 7
'> move 10 10
'> wait k33
'> up 7
'> down 8
'> move 20 20
'> wait k34
'> up 8
'> down 9
'> move 10 10
'> wait k35
'> up 9
'> down 0
'> move 20 20
'> wait k36
'> up 0
'> down grave
'> move 10 10
'> wait k37
'> up grave
'> down minus
'> move 20 20
'> wait k38
'> up minus
'> down equal
'> move 10 10
'> wait k39
'> up equal
'> down bracketleft
'> move 20 20
'> wait k40
'> up bracketleft
'> down bracketright
'> move 10 10
'> wait k41
'> up bracketright
'> down backslash
'> move 20 20
'> wait k42
'> up backslash
'> down semicolon
'> move 10 10
'> wait k43
'> up semicolon
'> down apostrophe
'> move 20 20
'> wait k44
'> up apostrophe
'> down comma
'> move 10 10
'> wait k45
'> up comma
'> down period
'> move 20 20
'> wait k46
'> up period
'> down slash
'> move 10 10
'> wait k47
'> up slash
'> down less
'> move 20 20
'> wait k48
'> up less
'> down space
'> move 10 10
'> wait k49
'> up space
'> up Control_L
'> move 20 20
SCREEN _NEWIMAGE(640, 480, 32)
DO WHILE _MOUSEX = -1 AND n < 500: _DELAY 0.01: n = n + 1: LOOP
DO WHILE _MOUSEINPUT: LOOP
OPEN "ready" FOR OUTPUT AS #1: CLOSE #1
RESTORE keys
DO
    READ nm
    IF nm = "" THEN EXIT DO
    i = i + 1
    Collect 1
    s = s + nm + ":" + hits + " |" + ink + " |" + downs + " |" + stuck + CHR$(10)
    OPEN "k" + LTRIM$(STR$(i)) FOR OUTPUT AS #1: CLOSE #1
LOOP
Collect 0
s = s + "end:" + hits + " |" + ink + " |" + downs + " |" + stuck + CHR$(10)
_DEST _CONSOLE
PRINT "complete"; timedout = 0; i
PRINT s;
SYSTEM

keys:
DATA a, b, c, d, e, f, g, h
DATA i, j, k, l, m, n, o, p
DATA q, r, s, t, u, v, w, x
DATA y, z, 1, 2, 3, 4, 5, 6
DATA 7, 8, 9, 0, grave, minus, equal, bracketleft
DATA bracketright, backslash, semicolon, apostrophe, comma, period, slash, less
DATA space
DATA ""

' Reads _KEYHIT, INKEY$ and the mouse until the pointer move that marks the key has arrived, the key's own press has been read and both key buffers are empty;
' then _KEYDOWN of each code pressed, and the previous key's pressed codes that are still down.
SUB Collect (needpress AS LONG)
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
            IF got AND (ncur > 0 OR needpress = 0) THEN EXIT DO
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
