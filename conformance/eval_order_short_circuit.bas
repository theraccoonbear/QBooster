' Order of evaluation around _ANDALSO, _ORELSE and _NEGATE operands that are operands of other operators (docs/adr/1129-operand-evaluation-order.md)
$CONSOLE:ONLY
' A FUNCTION that changes its argument, on one side of an operator whose
' other side is a short-circuit operator or _NEGATE reading the same variable.
' The order is g++'s for the C++ qb64pe 4.5.0 writes; another C++ compiler,
' or another GCC version, could give different output here.
DIM v AS SINGLE, i AS INTEGER
v = 1: PRINT "1 "; F(v) AND (v = 5 _ANDALSO v > 0)
v = 1: PRINT "2 "; F(v) AND (v = 1 _ORELSE v > 9)
v = 1: PRINT "3 "; F(v) AND _NEGATE v = 5
v = 1: PRINT "4 "; F(v) AND _NEGATE v = 1
v = 1: PRINT "5 "; F(v) OR (v = 5 _ANDALSO v > 0)
v = 1: PRINT "6 "; F(v) XOR (v = 5 _ANDALSO v > 0)
v = 1: PRINT "7 "; F(v) + (v = 5 _ORELSE v > 9)
v = 1: PRINT "8 "; F(v) * (v = 5 _ANDALSO 1)
v = 1: PRINT "9 "; (v = 5 _ANDALSO v > 0) AND F(v)
v = 1: PRINT "10 "; F(v) _ANDALSO v = 5
v = 1: PRINT "11 "; v = 5 _ANDALSO F(v)
v = 1: PRINT "12 "; F(v) AND (v _ANDALSO 1)
v = 1: PRINT "13 "; F(v) AND (v = 5 _ANDALSO F(v) = -1)
i = 1: PRINT "14 "; GI(i) AND (i = 11 _ORELSE 0)
i = 1: PRINT "15 "; GI(i) AND _NEGATE i - 11
i = 1: PRINT "16 "; GI(i) = 11 _ANDALSO i = 11
v = 1: IF F(v) AND (v = 5 _ANDALSO v > 0) THEN PRINT "17 then" ELSE PRINT "17 else"
v = 1: IF F(v) AND _NEGATE v = 1 THEN PRINT "18 then" ELSE PRINT "18 else"
SYSTEM

FUNCTION F% (x AS SINGLE)
    x = 5
    F% = -1
END FUNCTION

FUNCTION GI% (x AS INTEGER)
    x = x + 10
    GI% = x
END FUNCTION
