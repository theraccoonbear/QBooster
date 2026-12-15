' SUB parameters: by-reference passing of scalars, copies for expressions, parentheses and other types; CALL forms
$CONSOLE:ONLY
DIM i AS INTEGER, l AS LONG, s AS SINGLE, d AS DOUBLE, t AS STRING, q AS _INTEGER64, f AS _FLOAT
i = 1: l = 2: s = 3.5: d = 4.25: t = "x": q = 5: f = 6
Bump i, l, s, d, t, q, f
PRINT i; l; s; d; t; q; f
CALL Bump(i, l, s, d, t, q, f)
PRINT i; l; s; d; t; q; f
Bump (i), (l), (s), (d), (t), (q), (f)
PRINT i; l; s; d; t; q; f
Bump i + 0, l * 1, s, d, t + "", q, f
PRINT i; l; s; d; t; q; f
' a variable of another type is passed as a converted copy
Bump l, i, d, s, t, f, q
PRINT i; l; s; d; t; q; f
Bump 1, 2, 3, 4, "lit", 5, 6
s = 2.5
TakeInt s
PRINT s
s = 3.5
TakeInt s
PRINT s
d = 1.1
TakeSingle d
PRINT d
Outer i
PRINT i
NoArgs
CALL NoArgs
a% = 10
Suffixed a%, "abc"
PRINT a%
SYSTEM

SUB Bump (a AS INTEGER, b AS LONG, c AS SINGLE, e AS DOUBLE, g AS STRING, h AS _INTEGER64, k AS _FLOAT)
    a = a + 1: b = b + 1: c = c + 1: e = e + 1: g = g + "!": h = h + 1: k = k + 1
END SUB

SUB TakeInt (n AS INTEGER)
    PRINT "TakeInt"; n
END SUB

SUB TakeSingle (n AS SINGLE)
    PRINT "TakeSingle"; n
END SUB

SUB Outer (n AS INTEGER)
    Inner n
    Inner n
END SUB

SUB Inner (m AS INTEGER)
    m = m * 2
END SUB

SUB NoArgs
    PRINT "NoArgs"
END SUB

SUB Suffixed (n%, w$)
    n% = n% + LEN(w$)
END SUB
