' Operand evaluation order of binary operators when a FUNCTION has side effects (issue #129)
$CONSOLE:ONLY
' qb64pe writes these operators as C++ expressions whose operand order C++
' leaves unspecified; the expected output is what g++ (x86-64, -O0, as qb64pe
' 4.5.0 builds) does: arithmetic, logical and relational operators left to
' right; ^, string + and string comparisons are libqb calls (pow2, qbs_add,
' qbs_equal...) whose arguments g++ evaluates right to left. Another C++
' compiler could give different output here (docs/adr/1129-operand-evaluation-order.md).
DIM SHARED tr AS STRING
DIM v AS SINGLE, i AS INTEGER, r AS SINGLE, s AS STRING

tr = "": r = T(1) + T(2): PRINT "+ "; tr
tr = "": r = T(1) - T(2): PRINT "- "; tr
tr = "": r = T(1) * T(2): PRINT "* "; tr
tr = "": r = T(1) / T(2): PRINT "/ "; tr
tr = "": r = T(1) \ T(2): PRINT "\ "; tr
tr = "": r = T(1) MOD T(2): PRINT "MOD "; tr
tr = "": r = T(1) AND T(2): PRINT "AND "; tr
tr = "": r = T(1) OR T(2): PRINT "OR "; tr
tr = "": r = T(1) XOR T(2): PRINT "XOR "; tr
tr = "": r = T(1) EQV T(2): PRINT "EQV "; tr
tr = "": r = T(1) IMP T(2): PRINT "IMP "; tr
tr = "": r = T(1) < T(2): PRINT "< "; tr
tr = "": r = T(1) = T(2): PRINT "= "; tr
tr = "": r = T(1) <> T(2): PRINT "<> "; tr
tr = "": r = T(1) >= T(2): PRINT ">= "; tr
tr = "": r = T(1) ^ T(2): PRINT "^ "; tr
tr = "": r = T(1) + T(2) + T(3) + T(4): PRINT "+++ "; tr
tr = "": r = T(1) + T(2) * T(3): PRINT "+* "; tr
tr = "": r = T(1) * T(2) + T(3): PRINT "*+ "; tr
tr = "": r = T(1) ^ T(2) ^ T(3): PRINT "^^ "; tr
tr = "": s = TS(1) + TS(2): PRINT "s+ "; tr
tr = "": s = TS(1) + TS(2) + TS(3): PRINT "s++ "; tr
tr = "": r = TS(1) = TS(2): PRINT "s= "; tr
tr = "": r = TS(1) < TS(2): PRINT "s< "; tr
tr = "": r = TS(1) + TS(2) > TS(3): PRINT "s+> "; tr

v = 1: PRINT v + G(v); G(v) + v
v = 1: PRINT v - G(v); G(v) - v
v = 1: PRINT v * G(v); G(v) * v
v = 1: PRINT v / G(v); G(v) / v
v = 1: PRINT v < G(v); G(v) > v
v = 1: PRINT v = G(v); G(v) = v
v = 1: PRINT v ^ G(v); G(v) ^ v
v = 1: PRINT v + v * G(v); G(v) * v + v
v = 1: PRINT (v + 1) + G(v); G(v) + (v + 1)
v = 1: PRINT ABS(v + .5) + G(v); G(v) + ABS(v + .5)
i = 1: PRINT i + GI(i); GI(i) + i
i = 1: PRINT i - GI(i); GI(i) - i
i = 1: PRINT i \ GI(i); GI(i) \ i
i = 1: PRINT i MOD GI(i); GI(i) MOD i
i = 1: PRINT i AND GI(i); GI(i) AND i
i = 1: PRINT i OR GI(i); GI(i) OR i
i = 1: PRINT i XOR GI(i); GI(i) XOR i
i = 1: PRINT i < GI(i); GI(i) > i
i = 1: PRINT (i = 1) OR GI(i); GI(i) OR (i = 11)
i = 1: PRINT (i = 1) XOR (GI(i) = 11); (GI(i) = 21) XOR (i = 21)
i = 1: s = STR$(i) + STR$(GI(i)): PRINT s
i = 1: s = STR$(GI(i)) + STR$(i): PRINT s
i = 1: PRINT STR$(i) = STR$(GI(i)); STR$(GI(i)) = STR$(i)
SYSTEM

FUNCTION T% (n AS INTEGER)
    tr = tr + LTRIM$(STR$(n))
    T% = n
END FUNCTION

FUNCTION TS$ (n AS INTEGER)
    tr = tr + LTRIM$(STR$(n))
    TS$ = CHR$(64 + n)
END FUNCTION

FUNCTION G! (x AS SINGLE)
    x = x + 10
    G! = x
END FUNCTION

FUNCTION GI% (x AS INTEGER)
    x = x + 10
    GI% = x
END FUNCTION
