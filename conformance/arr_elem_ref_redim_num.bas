' A numeric, STRING * n or TYPE element passed to a SUB that resizes or erases its array: the parameter keeps its value, and a store through it is not in the array
$CONSOLE:ONLY
DEFLNG A-Z
TYPE inner
    v AS INTEGER
    f AS STRING * 4
END TYPE
TYPE t
    n AS LONG
    s AS STRING
    f AS STRING * 6
    i AS inner
END TYPE
REDIM SHARED a(0) AS LONG, d(0) AS DOUBLE, b(0) AS _UNSIGNED _BYTE, f(0) AS STRING * 5, r(0) AS t, i(0) AS INTEGER
DIM SHARED c(9) AS LONG, w(9) AS STRING, g(9) AS STRING * 5, u(9) AS t
REDIM SHARED s(0) AS SINGLE, q(0) AS _INTEGER64, x(0) AS _FLOAT
CALL fill: CALL ka(a(50)): PRINT UBOUND(a); a(50)
CALL fill: CALL kb(b(50)): PRINT UBOUND(b); b(50)
CALL fill: CALL ki(i(50)): PRINT UBOUND(i); i(50)
CALL fill: CALL ks(s(50)): PRINT UBOUND(s); s(50)
CALL fill: CALL kd(d(50)): PRINT UBOUND(d); d(50)
CALL fill: CALL kq(q(50)): PRINT UBOUND(q); q(50)
CALL fill: CALL kx(x(50)): PRINT UBOUND(x); x(50)
CALL fill: CALL kf(f(50)): PRINT UBOUND(f); "["; f(50); "]"
CALL fill: CALL grow(a(50)): PRINT UBOUND(a); a(50)
CALL fill: CALL keep(a(50)): PRINT UBOUND(a); a(50)
CALL fill: CALL keepf(f(50)): PRINT UBOUND(f); "["; f(50); "]"
CALL fill: CALL gone(a(50)): PRINT UBOUND(a); a(50)
CALL fill: CALL two(a(50), a(50), a(51)): PRINT UBOUND(a); a(50)
CALL fill: CALL outer(a(50)): PRINT UBOUND(a); a(50)
CALL fill: CALL passed(a(), a(50)): PRINT UBOUND(a); a(50)
CALL fill: CALL member(r(50).n): PRINT UBOUND(r); r(50).n
CALL fill: CALL memberf(r(50).f): PRINT UBOUND(r); "["; r(50).f; "]"
CALL fill: CALL memberi(r(50).i.v, r(50).i.f): PRINT UBOUND(r); r(50).i.v
CALL fill: CALL keepr(r(50).n): PRINT UBOUND(r); r(50).n
CALL fill: CALL whole(r(50)): PRINT UBOUND(r); r(50).n; "["; r(50).s; "]"
c(3) = 3: w(3) = "w 3": g(3) = "g 3": u(3).n = 3: u(3).s = "u 3": u(3).f = "f 3"
CALL fixed(c(3), w(3), g(3), u(3).n, u(3).s, u(3).f): PRINT c(3); w(3); " "; g(3); u(3).n; "["; u(3).s; "] "; u(3).f
CALL locals
CALL deep(3, 100)
CALL own(3, 100, "top")
CALL fill: PRINT a(50) + again(100); UBOUND(a)
CALL fill: PRINT plus(a(50), again(100)); UBOUND(a)
SYSTEM

SUB fill
    REDIM a(1000) AS LONG, d(1000) AS DOUBLE, b(1000) AS _UNSIGNED _BYTE, f(1000) AS STRING * 5, r(100) AS t, i(1000) AS INTEGER
    REDIM s(1000) AS SINGLE, q(1000) AS _INTEGER64, x(1000) AS _FLOAT
    FOR j = 0 TO 1000
        a(j) = j: d(j) = j + .5: b(j) = j AND 255: f(j) = "f" + STR$(j): i(j) = -j: s(j) = j + .25: q(j) = j * 3: x(j) = j + .75
    NEXT
    FOR j = 0 TO 100: r(j).n = j: r(j).s = "s" + STR$(j): r(j).f = "m" + STR$(j): r(j).i.v = j: r(j).i.f = "i" + STR$(j): NEXT
END SUB

FUNCTION again (n)
    REDIM a(n) AS LONG
    again = 1000
END FUNCTION

FUNCTION plus (v, w)
    plus = v + w
END FUNCTION

SUB ka (v)
    REDIM a(200) AS LONG
    PRINT v; : v = 5: PRINT v;
END SUB
SUB kb (v AS _UNSIGNED _BYTE)
    REDIM b(200) AS _UNSIGNED _BYTE
    PRINT v; : v = 5: PRINT v;
END SUB
SUB ki (v AS INTEGER)
    REDIM i(200) AS INTEGER
    PRINT v; : v = 5: PRINT v;
END SUB
SUB ks (v AS SINGLE)
    REDIM s(200) AS SINGLE
    PRINT v; : v = 5: PRINT v;
END SUB
SUB kd (v AS DOUBLE)
    REDIM d(200) AS DOUBLE
    PRINT v; : v = 5: PRINT v;
END SUB
SUB kq (v AS _INTEGER64)
    REDIM q(200) AS _INTEGER64
    PRINT v; : v = 5: PRINT v;
END SUB
SUB kx (v AS _FLOAT)
    REDIM x(200) AS _FLOAT
    PRINT v; : v = 5: PRINT v;
END SUB
SUB kf (v$)
    REDIM f(200) AS STRING * 5
    PRINT "["; v$; "] "; : v$ = "abc": PRINT v$;
END SUB
SUB grow (v)
    REDIM a(3000) AS LONG
    PRINT v; : v = 5: PRINT v;
END SUB
SUB keep (v)
    REDIM _PRESERVE a(3000) AS LONG
    PRINT v; : v = 5: PRINT v;
END SUB
SUB keepf (v$)
    REDIM _PRESERVE f(3000) AS STRING * 5
    PRINT "["; v$; "] "; : v$ = "abc": PRINT v$;
END SUB
SUB gone (v)
    ERASE a
    PRINT v; : v = 5: PRINT v;
    REDIM a(60) AS LONG
END SUB
SUB two (v, w, z)
    REDIM a(200) AS LONG
    v = 7: PRINT v; w; z;
END SUB
SUB outer (v)
    CALL ka(v)
    PRINT v;
END SUB
SUB passed (y() AS LONG, v)
    REDIM y(200) AS LONG
    PRINT v; UBOUND(y);
END SUB
SUB member (v)
    REDIM r(60) AS t
    PRINT v; : v = 5: PRINT v;
END SUB
SUB memberf (v$)
    REDIM r(60) AS t
    PRINT "["; v$; "] "; : v$ = "abc": PRINT v$;
END SUB
SUB memberi (v AS INTEGER, w$)
    REDIM r(60) AS t
    PRINT v; w$;
END SUB
SUB keepr (v)
    REDIM _PRESERVE r(200) AS t
    PRINT v; : v = 5: PRINT v;
END SUB
SUB whole (v AS t)
    REDIM r(60) AS t
    PRINT v.n; "["; v.f; "] "; : v.n = 5: v.f = "abc": PRINT v.n; v.f; " "; v.s;
END SUB
SUB fixed (v, v$, g$, n, s$, f$)
    PRINT v; v$; " "; g$; n; s$; " "; f$;
    ERASE c, w, g, u
    PRINT v; "["; v$; "] "; g$; n; "["; s$; "] "; f$;
    v = 5: v$ = "five": g$ = "six": n = 7: s$ = "seven": f$ = "eight"
    PRINT v; v$; " "; g$; n; s$; " "; f$
END SUB
SUB locals
    REDIM lp(1000) AS LONG, lw(1000) AS STRING * 5, lz(1000) AS STRING, lk(1000) AS LONG
    FOR j = 0 TO 1000: lp(j) = j: lw(j) = "w" + STR$(j): lz(j) = "z" + STR$(j): lk(j) = -j: NEXT
    CALL local3(lp(), lp(50), lw(), lw(50), lz(), lz(50), lk(50))
    PRINT UBOUND(lp); lp(50); "["; lw(50); "] ["; lz(50); "]"; lk(50)
END SUB
SUB local3 (lp() AS LONG, v, lw() AS STRING * 5, v$, lz() AS STRING, u$, k)
    REDIM lp(200) AS LONG, lw(200) AS STRING * 5, lz(200) AS STRING
    PRINT v; v$; " "; u$; k;
    v = 5: v$ = "five": u$ = "six": k = 7
    PRINT v; v$; " "; u$; k
END SUB
SUB deep (d, v) STATIC
    REDIM lp(1000) AS LONG
    PRINT "deep"; d; v;
    v = v + 1: PRINT v
    FOR j = 0 TO 1000: lp(j) = d * 1000 + j: NEXT
    IF d THEN CALL deep(d - 1, lp(50))
END SUB
SUB own (d, v, v$)
    REDIM lp(1000) AS LONG, lz(1000) AS STRING
    PRINT "own"; d; v; v$
    lp(50) = d * 1000: lz(50) = "z" + STR$(d)
    IF d THEN CALL own(d - 1, lp(50), lz(50))
    v = d: v$ = v$ + "+": PRINT lp(50); lz(50)
END SUB
