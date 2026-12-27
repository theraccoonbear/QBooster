' _MK$, _CV, MKI$ and CVI with STRING * n: stored padded or cut, read from a variable, an array element, a TYPE element and a parameter
$CONSOLE:ONLY
TYPE R
    k AS STRING * 8
END TYPE
DIM a AS STRING * 8, b AS STRING * 4, c AS STRING * 2, d AS STRING * 12
DIM arr(1) AS STRING * 8
DIM rec AS R
DIM q AS _INTEGER64
a = _MK$(_INTEGER64, 1234567890123)
q = _CV(_INTEGER64, a)
PRINT q; LEN(a)
b = _MK$(LONG, 70000)
PRINT _CV(LONG, b); LEN(b)
c = _MK$(INTEGER, 513)
PRINT _CV(INTEGER, c); ASC(c, 1); ASC(c, 2)
b = _MK$(_INTEGER64, 1234567890123)
PRINT "cut"; LEN(b); ASC(b, 1); ASC(b, 4); _CV(LONG, b)
d = _MK$(DOUBLE, 1.5)
PRINT "padded"; LEN(d); _CV(DOUBLE, d); ASC(d, 9); ASC(d, 12)
a = _MK$(SINGLE, 2.5)
PRINT _CV(SINGLE, a); ASC(a, 5)
c = MKI$(-2)
PRINT CVI(c); ASC(c, 1); ASC(c, 2)
b = MKL$(-3)
PRINT CVL(b)
a = MKD$(0.25)
PRINT CVD(a)
b = MKS$(0.5)
PRINT CVS(b)
arr(1) = _MK$(_INTEGER64, -99)
PRINT _CV(_INTEGER64, arr(1))
rec.k = _MK$(DOUBLE, 3.75)
PRINT _CV(DOUBLE, rec.k)
back a, b
PRINT "["; LEN(a); LEN(b)
SYSTEM

SUB back (x AS STRING * 8, y AS STRING * 4)
    x = _MK$(LONG, 41)
    y = _MK$(LONG, 42)
    PRINT _CV(LONG, x); _CV(LONG, y); LEN(x); LEN(y)
END SUB
