' probes parameters whose names differ only by type suffix: each is its own variable (#591, qb64pe.bas 'conflict with variable?')
$CONSOLE:ONLY
DIM s$, n
s$ = "ab"
n = 5
PRINT f$("x", 5)
PRINT g$(5, "y")
bump s$, n
PRINT s$; n
bump2 n, s$
PRINT s$; n
all7 1, 2, 3.5, 4.25, 5, "s", 7
mixed
SYSTEM

FUNCTION f$ (lnks$, lnks)
    f$ = lnks$ + STR$(lnks)
END FUNCTION

FUNCTION g$ (n, n$)
    g$ = n$ + STR$(n)
END FUNCTION

SUB bump (v$, v)
    v$ = v$ + "!"
    v = v + 1
END SUB

SUB bump2 (v, v$)
    v$ = v$ + "?"
    v = v * 2
END SUB

SUB all7 (n%, n&, n!, n#, n&&, n$, n~%)
    n% = n% + 10
    n& = n& + 20
    n! = n! + 30
    n# = n# + 40
    n&& = n&& + 50
    n$ = n$ + "!"
    n~% = n~% + 70
    PRINT n%; n&; n!; n#; n&&; n$; n~%
END SUB

SUB mixed
    DIM a$, a
    a$ = "loc"
    a = 3
    PRINT a$; a
    inner "q", 9
END SUB

SUB inner (a$, a)
    DIM b
    DIM b$
    b = a + 1
    b$ = a$ + "z"
    PRINT a$; a; b$; b
END SUB
