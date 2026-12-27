' one STRING * n variable, array element or TYPE field passed as several by-reference arguments: which copy the write-back keeps
$CONSOLE:ONLY
TYPE T
    s AS STRING * 4
    n AS LONG
END TYPE
DIM v AS STRING * 6, w AS STRING * 6
DIM a(1 TO 3) AS STRING * 5
DIM u AS T
DIM vs AS STRING

v = "abcdef"
two v, v
PRINT "["; v; "]"

v = "abcdef"
three v, v, v
PRINT "["; v; "]"

v = "abcdef"
mixed v, v, v
PRINT "["; v; "]"

v = "abcdef": w = "uvwxyz"
four v, w, v, w
PRINT "["; v; "]["; w; "]"

a(1) = "12345": a(2) = "abcde"
two a(1), a(1)
PRINT "["; a(1); "]"
two a(1), a(2)
PRINT "["; a(1); "]["; a(2); "]"
three a(2), a(2), a(2)
PRINT "["; a(2); "]"

u.s = "wxyz"
two u.s, u.s
PRINT "["; u.s; "]"
three u.s, u.s, u.s
PRINT "["; u.s; "]"

v = "abcdef"
vs = "plain"
lenmix v, vs, v
PRINT "["; v; "]["; vs; "]"

v = "abcdef"
SWAP2 v, v
PRINT "["; v; "]"

v = "abcdef"
back v, v, v
PRINT "["; v; "]"
SYSTEM

SUB two (p AS STRING * 6, q AS STRING * 6)
    p = "PPPPPP"
    q = "QQQQQQ"
END SUB

SUB three (p AS STRING * 6, q AS STRING * 6, r AS STRING * 6)
    r = "rrrrrr"
    p = "pppppp"
    q = "qqqqqq"
END SUB

SUB mixed (p AS STRING * 2, q AS STRING * 4, r AS STRING)
    PRINT LEN(p); LEN(q); LEN(r)
    p = "12"
    q = "3456"
    r = "xy"
END SUB

SUB four (p AS STRING * 6, q AS STRING * 6, r AS STRING * 6, s AS STRING * 6)
    p = "1"
    q = "2"
    r = "3"
    s = "4"
END SUB

SUB lenmix (p AS STRING * 6, q AS STRING, r AS STRING * 3)
    PRINT LEN(p); LEN(q); LEN(r); "["; p; "]["; q; "]["; r; "]"
    r = "RRR"
    q = "QQQQQQQQ"
    p = "P"
END SUB

SUB SWAP2 (p AS STRING * 6, q AS STRING * 6)
    DIM t AS STRING * 6
    t = p
    p = q
    q = "T" + t
END SUB

SUB back (p AS STRING * 6, q AS STRING * 6, r AS STRING * 6)
    PRINT "["; p; "]["; q; "]["; r; "]"
    p = "AAAAAA"
    PRINT "["; p; "]["; q; "]["; r; "]"
    q = "BBBBBB"
    PRINT "["; p; "]["; q; "]["; r; "]"
END SUB
