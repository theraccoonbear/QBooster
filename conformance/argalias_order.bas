' arguments with side effects, passed to one SUB: the order they run in, with fixed strings and aliased variables among them
$CONSOLE:ONLY
DIM SHARED k AS LONG
DIM v AS STRING * 4, w AS STRING * 4
DIM a(1 TO 5) AS LONG
DIM f(1 TO 5) AS STRING * 3
DIM n AS LONG, m AS LONG

PRINT "calls"
three1 tick(1), tick(2), tick(3)
three1 tick(1) + tick(2), tick(3), tick(4) * tick(5)
three2 tick(1), tick(2), tick(3)

PRINT "elements"
a(1) = 10: a(2) = 20: a(3) = 30
n = 1
three1 a(pick(1)), a(pick(2)), a(pick(3))
PRINT a(1); a(2); a(3)
three1 a(pick(2)), a(pick(2)), a(pick(2))
PRINT a(1); a(2); a(3)

PRINT "fixed strings"
v = "abcd": w = "wxyz"
fx v, tick(1), w
PRINT "["; v; "]["; w; "]"
fx2 v, w, tick(7)
PRINT "["; v; "]["; w; "]"
f(1) = "one": f(2) = "two": f(3) = "tri"
fx3 f(pick(1)), f(pick(2)), f(pick(3))
PRINT f(1); f(2); f(3)
fx3 f(pick(2)), f(pick(2)), f(pick(1))
PRINT f(1); f(2); f(3)

PRINT "aliased with calls"
n = 1
three1 n, tick(1), n
PRINT n
three1 n, n, tick(2)
PRINT n
fx2 v, v, tick(3)
PRINT "["; v; "]"
SYSTEM

FUNCTION tick& (x AS LONG)
    k = k + 1
    PRINT "tick"; x; "at"; k
    tick = x * 100 + k
END FUNCTION

FUNCTION pick& (x AS LONG)
    k = k + 1
    PRINT "pick"; x; "at"; k
    pick = x
END FUNCTION

SUB three1 (a AS LONG, b AS LONG, c AS LONG)
    PRINT a; b; c
    a = 1
    b = 2
    c = 3
END SUB

SUB three2 (a AS LONG, b AS LONG, c AS LONG)
    c = c + a
    PRINT a; b; c
END SUB

SUB fx (p AS STRING * 4, q AS LONG, r AS STRING * 4)
    PRINT "["; p; "]"; q; "["; r; "]"
    p = "1111"
    r = "2222"
END SUB

SUB fx2 (p AS STRING * 4, q AS STRING * 4, r AS LONG)
    PRINT "["; p; "]["; q; "]"; r
    p = "PPPP"
    q = "QQQQ"
END SUB

SUB fx3 (p AS STRING * 3, q AS STRING * 3, r AS STRING * 3)
    PRINT "["; p; "]["; q; "]["; r; "]"
    p = "AAA"
    q = "BBB"
    r = "CCC"
END SUB
