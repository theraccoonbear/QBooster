' STATIC name() is an array of its own without elements: a REDIM or DIM in the SUB allocates it, and it keeps its elements between calls
$CONSOLE:ONLY
DEFLNG A-Z
TYPE t
    n AS LONG
    s AS STRING
END TYPE
FOR r = 1 TO 3: CALL one: CALL two: CALL three: CALL plain: CALL allst: x = f(r): PRINT "f"; x: NEXT
CALL cond(1): CALL cond(0)
CALL er(1): CALL er(0): CALL er(0)
CALL rec(3)
FOR r = 1 TO 2: CALL fixed: CALL multi: CALL both: CALL whole: CALL unused: NEXT
ON ERROR GOTO h
CALL none: CALL none
FOR r = 1 TO 2: CALL dimconst: CALL dimvar: CALL dimst: NEXT
SYSTEM
h: PRINT "error"; ERR: RESUME NEXT
SUB one
    STATIC q() AS STRING, c
    c = c + 1
    REDIM _PRESERVE q(c * 10) AS STRING
    q(c) = "s" + STR$(c)
    PRINT "one"; c; q(1); q(2); q(3); UBOUND(q)
END SUB
SUB two
    STATIC q() AS LONG, c
    c = c + 1
    REDIM _PRESERVE q(c * 10) AS LONG
    q(c) = c
    PRINT "two"; c; q(1); q(2); q(3)
END SUB
SUB three
    STATIC q() AS t, c
    c = c + 1
    REDIM _PRESERVE q(c * 10) AS t
    q(c).s = "t" + STR$(c): q(c).n = c
    PRINT "three"; c; q(1).s; q(2).s; q(3).s; q(1).n
END SUB
SUB plain
    STATIC q() AS LONG, c
    c = c + 1
    IF c > 1 THEN PRINT "plain before"; UBOUND(q); q(1);
    REDIM q(c * 10) AS LONG
    PRINT "plain"; c; q(1); UBOUND(q)
    q(1) = c
END SUB
SUB allst STATIC
    c = c + 1
    REDIM _PRESERVE q(c * 10) AS LONG
    q(c) = c
    PRINT "all"; c; q(1); q(2); q(3)
END SUB
FUNCTION f (n)
    STATIC q() AS LONG
    REDIM _PRESERVE q(n) AS LONG
    q(n) = n
    FOR i = 0 TO n: t = t + q(i): NEXT
    f = t
END FUNCTION
SUB cond (n)
    STATIC q() AS LONG
    IF n THEN REDIM q(5) AS LONG: q(5) = 55
    PRINT "cond"; UBOUND(q); q(5)
END SUB
SUB er (n)
    STATIC q() AS LONG, c
    IF n THEN REDIM q(5) AS LONG: q(5) = 5: PRINT "er"; q(5): EXIT SUB
    c = c + 1
    IF c = 1 THEN PRINT "er"; q(5): ERASE q
    IF c = 2 THEN REDIM q(3) AS LONG: PRINT "er"; UBOUND(q); q(3)
END SUB
SUB rec (n)
    STATIC q() AS LONG
    REDIM _PRESERVE q(n + 5) AS LONG
    q(n) = n * 10
    IF n THEN CALL rec(n - 1)
    PRINT "rec"; n; UBOUND(q); q(n)
END SUB
SUB fixed
    STATIC q() AS STRING * 4, c
    c = c + 1
    REDIM _PRESERVE q(c * 3) AS STRING * 4
    q(c) = "f" + STR$(c)
    PRINT "fixed "; q(1); "|"; q(2); "|"
END SUB
SUB multi
    STATIC AS SINGLE q(), v(2)
    STATIC w$(), c
    c = c + 1
    IF c = 1 THEN REDIM q(3, 2) AS SINGLE, w$(4)
    q(1, 2) = q(1, 2) + 1.5: v(1) = v(1) + 0.5: w$(4) = w$(4) + "w"
    PRINT "multi"; q(1, 2); v(1); w$(4); UBOUND(q, 2)
END SUB
SUB both
    STATIC q() AS LONG
    STATIC q AS LONG
    q = q + 1
    REDIM _PRESERVE q(5) AS LONG
    q(1) = q(1) + 2
    PRINT "both"; q; q(1)
END SUB
SUB whole
    STATIC q() AS LONG
    CALL grow(q())
    PRINT "whole"; UBOUND(q); q(1)
END SUB
SUB grow (b() AS LONG)
    REDIM _PRESERVE b(7) AS LONG
    b(1) = b(1) + 10
END SUB
SUB unused
    STATIC q() AS LONG, z() AS STRING, y() AS t
    PRINT "unused"
END SUB
SUB none
    STATIC q() AS LONG
    PRINT "none": PRINT UBOUND(q)
    PRINT q(1)
END SUB
SUB dimconst
    STATIC q() AS LONG, w() AS STRING
    DIM q(3) AS LONG, w(2, 2) AS STRING
    q(1) = q(1) + 1: w(1, 2) = w(1, 2) + "w"
    PRINT "dimconst"; UBOUND(q); q(1); UBOUND(w, 2); w(1, 2)
END SUB
SUB dimvar
    STATIC q() AS LONG
    n = 3
    DIM q(n) AS LONG
    q(1) = q(1) + 1
    PRINT "dimvar"; UBOUND(q); q(1)
END SUB
SUB dimst STATIC
    STATIC q() AS LONG, w() AS LONG
    n = 3
    DIM q(n) AS LONG, w(4) AS LONG
    q(1) = q(1) + 1: w(1) = w(1) + 1
    PRINT "dimst"; UBOUND(q); q(1); UBOUND(w); w(1)
END SUB
