' Probes LEN of a TYPE variable: the sum of its elements' sizes with no padding, for each numeric element type alone and mixed
$CONSOLE:ONLY
TYPE TB
    x AS _BYTE
END TYPE
TYPE TUB
    x AS _UNSIGNED _BYTE
END TYPE
TYPE TI
    x AS INTEGER
END TYPE
TYPE TUI
    x AS _UNSIGNED INTEGER
END TYPE
TYPE TL
    x AS LONG
END TYPE
TYPE TUL
    x AS _UNSIGNED LONG
END TYPE
TYPE TQ
    x AS _INTEGER64
END TYPE
TYPE TUQ
    x AS _UNSIGNED _INTEGER64
END TYPE
TYPE TS
    x AS SINGLE
END TYPE
TYPE TD
    x AS DOUBLE
END TYPE
TYPE TF
    x AS _FLOAT
END TYPE
TYPE TOF
    x AS _OFFSET
END TYPE
TYPE TUOF
    x AS _UNSIGNED _OFFSET
END TYPE
TYPE Mixed
    b AS _BYTE
    d AS DOUBLE
    i AS INTEGER
    f AS _FLOAT
    l AS LONG
    ub AS _UNSIGNED _BYTE
    q AS _INTEGER64
    s AS SINGLE
END TYPE
DIM vb AS TB, vub AS TUB, vi AS TI, vui AS TUI, vl AS TL, vul AS TUL
DIM vq AS TQ, vuq AS TUQ, vs AS TS, vd AS TD, vf AS TF, vo AS TOF, vuo AS TUOF
DIM m AS Mixed
PRINT LEN(vb); LEN(vub); LEN(vi); LEN(vui); LEN(vl); LEN(vul)
PRINT LEN(vq); LEN(vuq); LEN(vs); LEN(vd); LEN(vf); LEN(vo); LEN(vuo)
PRINT LEN(m)
m.d = 1.5: m.l = 7
PRINT LEN(m)
DIM n AS LONG
n = LEN(m) * 2 + 1
PRINT n
Show m
ShowVal m
SYSTEM

SUB Show (p AS Mixed)
    PRINT LEN(p)
END SUB

SUB ShowVal (p AS Mixed)
    DIM local AS Mixed
    PRINT LEN(local) + LEN(p)
END SUB
