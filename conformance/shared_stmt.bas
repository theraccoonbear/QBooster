' The SHARED statement in a SUB or FUNCTION: plain names, suffixes, AS type, arrays with (), several names, SHARED AS type lists
$CONSOLE:ONLY
TYPE pt
    x AS INTEGER
    y AS INTEGER
END TYPE
DIM a, b$, c%, d&
DIM e AS LONG, f AS STRING, u AS _UNSIGNED INTEGER
DIM g(3) AS INTEGER, h$(2)
REDIM k&(4)
DIM p AS pt
DIM q AS DOUBLE, r AS DOUBLE
DIM fs AS STRING * 4
DIM SHARED t
a = 1.5: b$ = "bee": c% = 3: d& = 4
e = 5: f = "eff": u = 65535
g(1) = 11: h$(2) = "h2": k&(4) = 44
p.x = 7
q = 0.25: r = 0.5
fs = "abcd"
t = 9
ShowPlain
ShowAs
ShowArrays
ShowList
PRINT Total; Twice#
PRINT a; b$; c%; d&; e; f; u; p.y; q; r; fs
PRINT g(2); h$(1); UBOUND(k&); k&(6)
NotShared
PRINT t
SYSTEM

SUB ShowPlain
    SHARED a, b$, c%, d&
    PRINT a; b$; c%; d&
    a = a + 1: b$ = b$ + "!": c% = c% + 1: d& = d& + 1
END SUB

SUB ShowAs
    SHARED e AS LONG, f AS STRING, u AS _UNSIGNED INTEGER
    SHARED p AS pt, fs AS STRING * 4
    PRINT e; f; u; p.x; fs
    e = 50: f = "F": u = u + 1: p.y = 8: fs = "wxyz"
END SUB

SUB ShowArrays
    SHARED g() AS INTEGER, h$(), k&()
    PRINT g(1); h$(2); k&(4); UBOUND(k&)
    g(2) = 22: h$(1) = "h1"
    REDIM k&(6)
    k&(6) = 66
END SUB

SUB ShowList
    SHARED AS DOUBLE q, r
    PRINT q; r
    q = q * 2: r = r * 2
END SUB

FUNCTION Total
    SHARED c%, d&, t
    Total = c% + d& + t
END FUNCTION

FUNCTION Twice#
    SHARED AS DOUBLE q
    Twice# = q * 2
END FUNCTION

SUB NotShared
    SHARED t
    PRINT a; b$; c%; t
    t = t + 1
END SUB
