' probes a parameter against a local, a DIM or a SHARED name that differs by suffix or AS type (#591)
$CONSOLE:ONLY
DIM SHARED gl AS LONG
DIM SHARED gl$
DIM n$
DIM n AS INTEGER
n = 3
n$ = "s"
PRINT n; n$
gl = 11
gl$ = "g"
sa "a"
sb 4
sc 5
sd "d"
se "e"
PRINT gl; gl$
SYSTEM

SUB sa (n$)
    DIM n AS INTEGER
    n = 3
    PRINT n$; n
END SUB

SUB sb (n)
    DIM n AS INTEGER
    n = 3
    PRINT n
END SUB

SUB sc (n)
    DIM n$
    n$ = "loc"
    PRINT n; n$
END SUB

SUB sd (gl$)
    SHARED gl AS LONG
    gl = gl + 1
    PRINT gl$; gl
END SUB

SUB se (v$)
    SHARED gl$
    gl$ = gl$ + v$
    PRINT gl$
END SUB
