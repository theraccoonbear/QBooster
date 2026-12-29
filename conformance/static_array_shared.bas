' STATIC name() is the SHARED array of that name and type if there is one, and an array of its own if that one has another type or is not SHARED
$CONSOLE:ONLY
DEFLNG A-Z
TYPE t
    n AS LONG
    s AS STRING
END TYPE
REDIM SHARED g(3) AS LONG, k(3) AS STRING, z(3) AS t, m(3) AS STRING * 4, two(3, 3) AS LONG
REDIM SHARED o(3) AS SINGLE, p(3) AS LONG, q(3) AS LONG
DIM SHARED c(3) AS LONG, scalar AS LONG
REDIM w(3) AS LONG, x(3) AS LONG
g(3) = 33: k(3) = "k": z(3).n = 3: z(3).s = "z": m(3) = "abcd": two(3, 2) = 32: o(3) = 1.5: p(3) = 44: q(3) = 55
c(3) = 66: scalar = 5: w(3) = 77: x(3) = 88
FOR r = 1 TO 2: CALL kept: CALL strs: CALL typed: CALL fixed: NEXT
PRINT UBOUND(g); g(1); g(3); UBOUND(k); k(1); " "; k(3); UBOUND(z); z(1).n; z(1).s; z(3).n; z(3).s; UBOUND(m); m(1); " "; m(3)
FOR r = 1 TO 2: CALL dims: CALL other: CALL named: CALL allst: CALL whole: CALL scal: NEXT
PRINT UBOUND(two); UBOUND(two, 2); two(1, 1); UBOUND(o); o(1); o(3); UBOUND(w); w(1); w(3); UBOUND(x); x(1); x(3)
PRINT UBOUND(p); p(1); p(3); UBOUND(q); q(1); q(3); scalar; f(2); f(3)
ON ERROR GOTO h
CALL constb: CALL constb: PRINT UBOUND(c); c(1); c(3)
CALL dimmed: PRINT UBOUND(g); g(1): ERASE g: CALL dimmed: CALL dimmed: PRINT UBOUND(g); g(1)
SYSTEM
h: PRINT "error"; ERR; _ERRORLINE: RESUME NEXT
SUB kept
    STATIC g() AS LONG
    PRINT "kept"; UBOUND(g); g(1);
    REDIM _PRESERVE g(9) AS LONG
    g(1) = g(1) + 7
    PRINT UBOUND(g); g(1); g(3)
END SUB
SUB strs
    STATIC k$()
    REDIM _PRESERVE k$(9)
    k$(1) = k$(1) + "x"
    PRINT "strs"; UBOUND(k$); k$(1); " "; k$(3)
END SUB
SUB typed
    STATIC z() AS t
    REDIM _PRESERVE z(9) AS t
    z(1).s = z(1).s + "a": z(1).n = z(1).n + 1
    PRINT "typed"; UBOUND(z); z(1).s; z(1).n; z(3).s
END SUB
SUB fixed
    STATIC m() AS STRING * 4
    REDIM _PRESERVE m(9) AS STRING * 4
    m(1) = "m" + LTRIM$(STR$(ASC(m(1)) + 1))
    PRINT "fixed"; UBOUND(m); m(1); " "; m(3)
END SUB
SUB dims
    STATIC two() AS LONG
    PRINT "dims"; UBOUND(two); two(3, 2);
    REDIM two(9, 2) AS LONG
    two(1, 1) = two(1, 1) + 7
    PRINT UBOUND(two); UBOUND(two, 2); two(1, 1)
END SUB
SUB other
    STATIC o() AS LONG, w() AS LONG
    REDIM _PRESERVE o(9) AS LONG, w(9) AS LONG
    o(1) = o(1) + 7: w(1) = w(1) + 2
    PRINT "other"; UBOUND(o); o(1); o(3); UBOUND(w); w(1); w(3)
END SUB
SUB named
    SHARED x() AS LONG
    STATIC x() AS LONG
    REDIM _PRESERVE x(9) AS LONG
    x(1) = x(1) + 7
    PRINT "named"; UBOUND(x); x(1); x(3)
END SUB
SUB allst STATIC
    STATIC p() AS LONG
    REDIM _PRESERVE p(9) AS LONG
    p(1) = p(1) + 7
    PRINT "allst"; UBOUND(p); p(1); p(3)
END SUB
SUB whole
    STATIC q() AS LONG
    PRINT "whole"; UBOUND(q); q(3);
    CALL grow(q())
    PRINT UBOUND(q); q(1); q(3)
END SUB
SUB grow (b() AS LONG)
    REDIM b(7) AS LONG
    b(1) = 4
END SUB
SUB scal
    STATIC scalar() AS LONG
    REDIM _PRESERVE scalar(9) AS LONG
    scalar(1) = scalar(1) + 7: scalar = scalar + 1
    PRINT "scal"; UBOUND(scalar); scalar(1); scalar
END SUB
FUNCTION f (n)
    STATIC AS LONG g()
    g(n) = g(n) + 1
    f = g(n)
END FUNCTION
SUB constb
    STATIC c() AS LONG
    PRINT "const"; UBOUND(c); c(3)
    REDIM _PRESERVE c(9) AS LONG
    DIM c(8) AS LONG
    c(1) = c(1) + 7
    PRINT "const"; UBOUND(c); c(1); c(3)
END SUB
SUB dimmed
    STATIC g() AS LONG
    DIM g(5) AS LONG
    g(1) = g(1) + 7
    PRINT "dimmed"; UBOUND(g); g(1)
END SUB
