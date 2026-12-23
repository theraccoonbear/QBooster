' INT and FIX of _FLOAT operands and of expressions whose C type is long double: the floor acts on the long double (64-bit mantissa)
' requires: x87-long-double
$CONSOLE:ONLY
Dim f As _Float, lat As Single
lat = CVS(MKL$(&H3E024120))
f = (lat * 0.5## + 0.5##) * 511##
Print "_FLOAT: INT"; Int(f); " FIX"; Fix(f); " -INT"; Int(-f); " -FIX"; Fix(-f)
Print "SINGLE times _FLOAT literal: INT"; Int((lat * 0.5## + 0.5##) * 511##); " FIX"; Fix((lat * 0.5## + 0.5##) * 511##)
f = 287.99999999999999999##
Print "_FLOAT just below 288: INT"; Int(f); " FIX"; Fix(f); " -INT"; Int(-f); " -FIX"; Fix(-f)
f = 288.00000000000000001##
Print "_FLOAT just above 288: INT"; Int(f); " FIX"; Fix(f); " -INT"; Int(-f); " -FIX"; Fix(-f)
SYSTEM
