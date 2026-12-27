' a STRING * n argument is copied when the callee is entered (after the other arguments ran) and written back when it returns, in parameter order
$CONSOLE:ONLY
DIM SHARED gs AS STRING * 4
DIM v AS STRING * 4, w AS STRING * 4
DIM SHARED f(1 TO 3) AS STRING * 4
v = "abcd": w = "wxyz": gs = "gggg"

PRINT "side effect before the copy"
sx gs, bump&, gs
PRINT gs
gs = "gggg"
sx w, bump&, gs
PRINT "["; w; "]["; gs; "]"
gs = "gggg"
sx gs, 1, w
PRINT "["; gs; "]["; w; "]"

PRINT "write-back when the function returns"
v = "abcd"
PRINT f1(v); f2(v); v
v = "abcd"
PRINT f1(v) + f2(v); v
v = "abcd"
PRINT f2(v) + f1(v); v
v = "abcd"
PRINT s1(v); s2(v); v
v = "abcd"
PRINT d1(v) + d2(v); v

PRINT "elements"
f(1) = "one.": f(2) = "two.": f(3) = "tri."
PRINT f1(f(2)); f2(f(2)); f(1); f(2); f(3)
sx f(pick&(1)), pick&(2), f(pick&(3))
PRINT f(1); f(2); f(3)
SYSTEM

FUNCTION bump&
    gs = "BUMP"
    bump = 5
END FUNCTION

FUNCTION pick& (x AS LONG)
    PRINT "pick"; x
    f(x) = "mod" + LTRIM$(STR$(x))
    pick = x
END FUNCTION

SUB sx (p AS STRING * 4, n AS LONG, q AS STRING * 4)
    PRINT "["; p; "]"; n; "["; q; "]"
    p = "PPPP"
    q = "QQQQ"
END SUB

FUNCTION f1& (p AS STRING * 4)
    PRINT "f1 sees ["; p; "]"
    p = "1111"
    f1 = 1
END FUNCTION

FUNCTION f2& (p AS STRING * 4)
    PRINT "f2 sees ["; p; "]"
    p = "2222"
    f2 = 2
END FUNCTION

FUNCTION s1$ (p AS STRING * 4)
    p = "AAAA"
    s1 = "s1"
END FUNCTION

FUNCTION s2$ (p AS STRING * 4)
    PRINT "s2 sees ["; p; "]"
    p = "BBBB"
    s2 = "s2"
END FUNCTION

FUNCTION d1# (p AS STRING * 4)
    p = "CCCC"
    d1 = 1.5
END FUNCTION

FUNCTION d2# (p AS STRING * 4)
    PRINT "d2 sees ["; p; "]"
    p = "DDDD"
    d2 = 2.5
END FUNCTION
