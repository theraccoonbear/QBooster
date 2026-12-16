' probes: a string assigned from a failing string array element copies element 0, as qb64pe's unguarded qbs_set does (#121)
$CONSOLE:ONLY
DIM s(2) AS STRING, e AS STRING, f AS STRING * 4, a(2) AS STRING * 4, g AS STRING * 6
ON ERROR GOTO bad
s(0) = "keep"
s(1) = "one"
a(0) = "ab"
a(1) = "cd"
e = "init"
e = s(5)
PRINT "A["; e; "]"
f = "zz"
f = a(5)
PRINT "B["; f; "]"
e = "init"
e = s(5) + "x"
PRINT "C["; e; "]"
e = "init"
e = "q" + s(6)
PRINT "D["; e; "]"
e = "abcd"
MID$(e, 1, 2) = s(7)
PRINT "E["; e; "]"
e = "init"
e = a(5)
PRINT "F["; e; "]"
g = "init"
g = s(5)
PRINT "G["; g; "]"
e = "init"
e = LEFT$(s(5), 2)
PRINT "H["; e; "]"
e = "init"
e = UCASE$(s(5))
PRINT "I["; e; "]"
e = "init"
e = s(5) + s(6)
PRINT "J["; e; "]"
e = "init"
e = STR$(LEN(s(5)))
PRINT "K["; e; "]"
e = "init"
e = Pick$(s(5))
PRINT "L["; e; "]"
PRINT "M"; Show(s(5))
PRINT "N["; e; "]"
SELECT CASE s(5)
    CASE "keep"
        PRINT "O keep"
    CASE ELSE
        PRINT "O else"
END SELECT
e = "init"
s(5) = "w"
PRINT "P["; s(0); "]["; e; "]"
s(1) = s(5)
PRINT "Q["; s(1); "]"
SYSTEM
bad:
PRINT "error"; ERR
RESUME NEXT

FUNCTION Pick$ (x AS STRING)
    Pick$ = x
END FUNCTION

FUNCTION Show% (x AS STRING)
    PRINT "in Show ["; x; "]"
    Show% = 1
END FUNCTION
