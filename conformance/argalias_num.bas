' one variable passed as several by-reference arguments of every numeric type, a variable-length STRING, an array element, a TYPE field and a UDT
$CONSOLE:ONLY
TYPE P2
    x AS INTEGER
    y AS DOUBLE
    s AS STRING * 3
END TYPE
DIM i AS INTEGER, l AS LONG, g AS SINGLE, d AS DOUBLE, q AS _INTEGER64, b AS _BYTE
DIM s AS STRING
DIM ai(1 TO 3) AS INTEGER, ad(1 TO 3) AS DOUBLE, ast(1 TO 3) AS STRING
DIM u AS P2, w AS P2

i = 5: ints i, i, i
PRINT i
l = 7: longs l, l
PRINT l
g = 1.5: sngs g, g
PRINT g
d = 2.25: dbls d, d, d
PRINT d
q = 9: i64 q, q
PRINT q
b = 3: bytes b, b
PRINT b
s = "str": strs s, s, s
PRINT "["; s; "]"
ai(2) = 10: ints ai(2), ai(2), ai(2)
PRINT ai(1); ai(2); ai(3)
ad(3) = 0.5: dbls ad(3), ad(3), ad(3)
PRINT ad(1); ad(2); ad(3)
ast(1) = "e": strs ast(1), ast(1), ast(1)
PRINT "["; ast(1); "]"
u.x = 4: ints u.x, u.x, u.x
PRINT u.x
u.y = 8: dbls u.y, u.y, u.y
PRINT u.y
u.x = 1: u.y = 2: u.s = "abc"
w = u
udts u, u
PRINT u.x; u.y; "["; u.s; "]"
udts u, w
PRINT u.x; u.y; "["; u.s; "]"; w.x; w.y; "["; w.s; "]"
ints ai(2), ai(2), i
PRINT ai(2); i

i = 1: l = 2
mixnum i, l, i, l, i
PRINT i; l
i = 3
rd i, (i)
PRINT i
SYSTEM

SUB ints (a AS INTEGER, b AS INTEGER, c AS INTEGER)
    a = a + 1
    b = b * 10
    c = c - 2
    PRINT a; b; c
END SUB

SUB longs (a AS LONG, b AS LONG)
    a = a + 1
    b = b * 10
    PRINT a; b
END SUB

SUB sngs (a AS SINGLE, b AS SINGLE)
    a = a + 1
    b = b * 3
    PRINT a; b
END SUB

SUB dbls (a AS DOUBLE, b AS DOUBLE, c AS DOUBLE)
    a = a + 1
    b = b * 3
    c = c / 4
    PRINT a; b; c
END SUB

SUB i64 (a AS _INTEGER64, b AS _INTEGER64)
    a = a + 1
    b = b * 10
    PRINT a; b
END SUB

SUB bytes (a AS _BYTE, b AS _BYTE)
    a = a + 1
    b = b * 10
    PRINT a; b
END SUB

SUB strs (a AS STRING, b AS STRING, c AS STRING)
    a = a + "1"
    b = b + "2"
    c = c + "3"
    PRINT a; ","; b; ","; c
END SUB

SUB udts (a AS P2, b AS P2)
    a.x = a.x + 1
    b.x = b.x + 10
    b.y = b.y * 2
    a.s = "xyz"
    b.s = "q"
    PRINT a.x; b.x; a.y; b.y
END SUB

SUB mixnum (a AS INTEGER, b AS LONG, c AS INTEGER, d AS LONG, e AS INTEGER)
    a = a + 1
    b = b + 1
    c = c + 10
    d = d + 10
    e = e + 100
    PRINT a; b; c; d; e
END SUB

SUB rd (a AS INTEGER, b AS INTEGER)
    a = a + 1
    PRINT a; b
END SUB
