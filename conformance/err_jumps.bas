' An error in the condition or value of a jump: the first statement after the jump acts (PSET would do nothing with the error pending)
$CONSOLE:ONLY
DEFLNG A-Z
DIM SHARED e(9) AS LONG, im, h
im = _NEWIMAGE(64, 64, 256): _DEST im: _SOURCE im
ON ERROR GOTO fail
n "THEN GOTO": IF e(99) = 0 THEN GOTO a1
r 0
a1: PSET (5, 5), 3: r POINT(5, 5)
n "THEN line": IF e(99) = 0 THEN 10
r 0
10 PSET (5, 5), 3: r POINT(5, 5)
n "ELSE line": IF e(99) THEN 20 ELSE 30
20 r 0
30 PSET (5, 5), 3: r POINT(5, 5)
n "IF GOTO": IF e(99) = 0 GOTO a2
r 0
a2: PSET (5, 5), 3: r POINT(5, 5)
n "THEN GOSUB": IF e(99) = 0 THEN GOSUB s1
r POINT(5, 5)
n "THEN": IF e(99) = 0 THEN PSET (5, 5), 3
r POINT(5, 5)
n "THEN block"
IF e(99) = 0 THEN
    PSET (5, 5), 3
END IF
r POINT(5, 5)
n "ELSE block"
IF e(99) THEN
    r 0
ELSE
    PSET (5, 5), 3
END IF
r POINT(5, 5)
n "ELSEIF block"
IF e(0) THEN
    r 0
ELSEIF e(99) = 0 THEN
    PSET (5, 5), 3
END IF
r POINT(5, 5)
n "ELSEIF ELSE"
IF e(0) THEN
    r 0
ELSEIF e(99) THEN
    r 0
ELSE
    PSET (5, 5), 3
END IF
r POINT(5, 5)
n "ELSEIF GOTO"
IF e(0) THEN
    r 0
ELSEIF e(99) = 0 THEN
    GOTO a3
END IF
a3: PSET (5, 5), 3: r POINT(5, 5)
n "SELECT CASE"
SELECT CASE e(99)
    CASE 0: PSET (5, 5), 3
END SELECT
r POINT(5, 5)
n "CASE"
SELECT CASE 0
    CASE e(99): PSET (5, 5), 3
END SELECT
r POINT(5, 5)
n "CASE TO"
SELECT CASE 0
    CASE 5 TO e(99): r 0
    CASE IS < e(99) + 1: PSET (5, 5), 3
END SELECT
r POINT(5, 5)
n "CASE ELSE"
SELECT CASE 0
    CASE e(99) + 1: r 0
    CASE ELSE: PSET (5, 5), 3
END SELECT
r POINT(5, 5)
n "END SELECT"
SELECT CASE 0
    CASE e(99) + 1: r 0
END SELECT
PSET (5, 5), 3
r POINT(5, 5)
n "CASE GOTO"
SELECT CASE 0
    CASE e(99): GOTO a4
END SELECT
a4: PSET (5, 5), 3: r POINT(5, 5)
n "WHILE": k = 0
h = 99: WHILE e(h) = k
    PSET (5, 5), 3: k = k + 1
WEND
r POINT(5, 5)
n "WHILE left"
h = 99: WHILE e(h): r 1: WEND
PSET (5, 5), 3: r POINT(5, 5)
n "DO WHILE": k = 0
h = 99: DO WHILE e(h) = k
    PSET (5, 5), 3: k = k + 1
LOOP
r POINT(5, 5)
n "DO UNTIL"
h = 99: DO UNTIL e(h) = 0: r 1: LOOP
PSET (5, 5), 3: r POINT(5, 5)
n "LOOP WHILE"
h = 99: DO: LOOP WHILE e(h)
PSET (5, 5), 3: r POINT(5, 5)
n "LOOP UNTIL"
h = 99: DO: LOOP UNTIL e(h) = 0
PSET (5, 5), 3: r POINT(5, 5)
n "FOR"
FOR i = e(99) TO 0: PSET (5, 5), 3: NEXT
r POINT(5, 5)
n "FOR left"
FOR i = 1 TO e(99): r 0: NEXT
PSET (5, 5), 3: r POINT(5, 5)
n "FOR STEP"
FOR i = 1 TO 1 STEP e(99) + 1: PSET (5, 5), 3: NEXT
r POINT(5, 5)
n "EXIT DO"
DO
    IF e(99) = 0 THEN EXIT DO
LOOP
PSET (5, 5), 3: r POINT(5, 5)
n "EXIT FOR"
FOR i = 1 TO 2
    IF e(99) = 0 THEN EXIT FOR
NEXT
PSET (5, 5), 3: r POINT(5, 5): r i
n "_CONTINUE"
FOR i = 1 TO 2
    IF e(99) = 0 THEN _CONTINUE
    r 0
NEXT
PSET (5, 5), 3: r POINT(5, 5)
n "RETURN": GOSUB s2
PSET (5, 5), 3: r POINT(5, 5)
n "RETURN label": GOSUB s3
r 0
a5: PSET (5, 5), 3: r POINT(5, 5)
n "RETURN empty": RETURN a6
r 0
a6: PSET (5, 5), 3: r POINT(5, 5)
n "EXIT SUB": left
PSET (5, 5), 3: r POINT(5, 5)
n "FUNCTION": k = leftf(1)
PSET (5, 5), 3: r POINT(5, 5)
SYSTEM
s1: PSET (5, 5), 3: RETURN
s2: IF e(99) = 0 THEN RETURN
r 0: RETURN
s3: IF e(99) = 0 THEN RETURN a5
r 0: RETURN
fail: d = _DEST: _DEST _CONSOLE: PRINT " error"; ERR; "line"; _ERRORLINE;: _DEST d: h = 0: RESUME NEXT

SUB n (t$)
    CLS
    d = _DEST: _DEST _CONSOLE: PRINT: PRINT t$; ":";: _DEST d
END SUB
SUB r (v)
    d = _DEST: _DEST _CONSOLE: PRINT v;: _DEST d
END SUB
SUB left
    IF e(99) = 0 THEN EXIT SUB
    r 0
END SUB
FUNCTION leftf (v)
    leftf = v
    IF e(99) = 0 THEN EXIT FUNCTION
    r 0
END FUNCTION
