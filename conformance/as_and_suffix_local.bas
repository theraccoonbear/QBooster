' A local or module variable declared AS type and the same name with another type suffix: DIM, STATIC, SHARED and AS STRING * n, each its own variable
$CONSOLE:ONLY
DIM typ AS LONG
DIM sp AS STRING * 1
DIM SHARED gv AS INTEGER
typ = 11: typ$ = "mod": typ% = 12
sp = "z": sp% = 66
gv = 5: gv$ = "g": gv& = 7
PRINT typ; typ$; typ%; sp; sp%; gv; gv$; gv&
Loc
UseShared
SYSTEM

SUB Loc
    DIM a AS LONG
    DIM b AS STRING * 2
    STATIC c AS SINGLE
    a = 1: a$ = "a$": a# = 2.5
    b = "bcd": b% = 9
    c = 3.5: c$ = "c$": c% = 4
    PRINT a; a$; a#; b; b%; c; c$; c%
END SUB

SUB UseShared
    SHARED typ AS LONG
    typ$ = "inner"
    typ = typ + 1
    PRINT typ; typ$; gv; gv$; gv&
END SUB
