' DEF statements follow source order through SUBs and FUNCTIONs: parameters, results, locals, SHARED, STATIC, arrays
$CONSOLE:ONLY
SUB before
    x = 34.5
    PRINT x!; x
END SUB

before
DEFLNG A-Z

SUB after
    x = 56.5
    PRINT x&; x
END SUB

after
' a DEF inside a SUB holds for the source after it, module code included
SUB setdbl
    DEFDBL D
END SUB
d = 1 / 3: PRINT d
PRINT half(9), twice(2.6)
' DIM, REDIM and implicit arrays without a suffix or AS
DEFSTR S
DIM sa(2)
sa(1) = "one": PRINT sa(1)
REDIM sb(1 TO 3)
sb(3) = "three": PRINT sb(3); UBOUND(sb)
sc(4) = "four": PRINT sc(4)
DIM sv
sv = "scalar": PRINT sv
' FOR counter
DEFINT F
FOR f = 1.5 TO 3: PRINT f;: NEXT: PRINT
' SHARED and STATIC in a SUB
DEFINT L
lv = 3.5
showshared
counter
counter
DEFINT Z
DIM zz(2)
fill zz()
PRINT zz(1); zz(2)
SYSTEM

FUNCTION half (n)
    half = n / 2
END FUNCTION

DEFSNG T
FUNCTION twice (v)
    twice = v * 2
END FUNCTION

SUB showshared
    SHARED lv
    PRINT lv
END SUB

SUB counter
    STATIC lw
    lw = lw + 1.5: PRINT lw
END SUB

SUB fill (z())
    z(1) = 1.5: z(2) = 2.5
END SUB
