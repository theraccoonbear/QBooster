' DIM SHARED AS type list: every name of the list is shared with SUBs and FUNCTIONs
$CONSOLE:ONLY
DIM SHARED AS INTEGER a, b(3)
DIM SHARED AS _UNSIGNED _BYTE c, d(1)
DIM SHARED AS STRING * 2 e, g(1)
DIM SHARED AS STRING h
a = 1: b(3) = 2: c = 255: d(1) = 3: e = "xyz": g(1) = "w": h = "var"
s
PRINT a; b(3); c; d(1); "["; e; "]["; g(1); "]["; h; "]"
SYSTEM

SUB s
    PRINT a; b(3); c; d(1); "["; e; "]["; g(1); "]["; h; "]"
    a = a + 10: b(3) = b(3) + 10: c = c + 1: d(1) = d(1) * 2: e = "q": g(1) = "rs": h = h + "!"
END SUB
