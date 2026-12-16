' Errors raised by numeric statements and conditions (array subscripts, SQR, LOG, EXP, CINT, CLNG, CSNG, ^) under ON ERROR RESUME NEXT, next to statements built from operators and SIN COS TAN ATN ABS SGN INT FIX _PI, which raise none
$CONSOLE:ONLY
TYPE pt
    x AS SINGLE
    v(1 TO 3) AS INTEGER
END TYPE
DIM a(1 TO 3) AS INTEGER, s(2) AS SINGLE, p(1 TO 2) AS pt, q AS pt
DIM i AS INTEGER, k AS INTEGER, n AS LONG, x AS SINGLE, d AS DOUBLE, t AS INTEGER
ON ERROR GOTO handler

a(1) = 10: a(2) = 20: a(3) = 30
i = 4
a(i) = 5
PRINT "store a(4):"; a(1); a(2); a(3)
k = a(i) + 1
PRINT "load a(4):"; k
s(i) = 1.5
PRINT "store s(4):"; s(0)
p(i).x = 2
PRINT "store p(4).x:"; p(1).x
q.v(i) = 7
PRINT "store q.v(4):"; q.v(1)
k = q.v(i)
PRINT "load q.v(4):"; k

IF a(i) THEN PRINT "IF a(4) entered" ELSE PRINT "IF a(4) else"
IF a(1) = 0 THEN
    PRINT "not here"
ELSEIF a(i) > 100 THEN
    PRINT "ELSEIF a(4) entered"
END IF
IF a(2) = 20 THEN PRINT "IF a(2) = 20"
IF SQR(-1) > 0 THEN PRINT "IF SQR(-1) entered" ELSE PRINT "IF SQR(-1) else"
IF LOG(0) THEN PRINT "IF LOG(0) entered"

SELECT CASE a(i)
    CASE 0: PRINT "CASE 0"
    CASE ELSE: PRINT "CASE ELSE"
END SELECT
SELECT CASE a(1)
    CASE a(i): PRINT "CASE a(4)"
    CASE 10: PRINT "CASE 10"
END SELECT
SELECT CASE k
    CASE 1 TO 3: PRINT "CASE 1 TO 3"
    CASE IS > SIN(0): PRINT "CASE IS > SIN(0)"
END SELECT

n = 0
DO WHILE a(i + n) = 0
    n = n + 1
    IF n > 2 THEN EXIT DO
LOOP
PRINT "DO WHILE:"; n
n = 0
DO
    n = n + 1
LOOP UNTIL a(i) OR n > 2
PRINT "LOOP UNTIL:"; n
n = 0
WHILE a(n + 1) > 0
    n = n + 1
    IF n > 4 THEN GOTO wend_done
WEND
wend_done:
PRINT "WHILE:"; n

n = 0
FOR k = a(i) TO 2
    n = n + 1
NEXT
PRINT "FOR from a(4):"; n; k
n = 0
FOR k = 1 TO a(i) + 2
    n = n + 1
NEXT
PRINT "FOR to a(4):"; n; k
n = 0
FOR k = 1 TO 3 STEP a(i) + 1
    n = n + 1
NEXT
PRINT "FOR step a(4):"; n; k
FOR i = 1 TO 3
    a(i) = a(i) * 2
NEXT
PRINT "FOR ok:"; a(1); a(2); a(3); i

x = 1E+30
t = CINT(x)
PRINT "CINT:"; t
n = CLNG(x)
PRINT "CLNG:"; n
d = 1E+300
x = CSNG(d)
PRINT "CSNG:"; x
x = EXP(100)
PRINT "EXP:"; x
d = (-8) ^ (1 / 3)
PRINT "^:"; d
d = SQR(-4)
PRINT "SQR:"; d

x = 0.5
d = SIN(x) + COS(x) - TAN(x) * ATN(x)
PRINT "trig:"; d
t = ABS(-3) + SGN(-2) + INT(-1.5) + FIX(-1.5)
PRINT "int:"; t
d = _PI(2) - _PI
PRINT "pi:"; d
IF ABS(x - 0.5) < 0.001 AND SGN(x) = 1 THEN PRINT "quiet IF"
d = 1 / 0
PRINT "1/0:"; d
t = 7 \ 2 + 7 MOD 3
PRINT "idiv mod:"; t
PRINT "done"
SYSTEM

handler:
PRINT "error"; ERR; "at line"; _ERRORLINE
RESUME NEXT
