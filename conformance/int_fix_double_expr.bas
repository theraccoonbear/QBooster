' INT and FIX of SINGLE-typed expressions whose C value is a double (a SINGLE times a decimal literal) just below an integer: the floor and truncation act on the double, not on a SINGLE narrowing of it
$CONSOLE:ONLY
Const GB = 512
Dim lat As Single, s As Single, d As Double, k As Long, v As Double

lat = CVS(MKL$(&H3E024120))
Print "INT +:"; Int((lat * 0.5 + 0.5) * (GB - 1))
Print "FIX +:"; Fix((lat * 0.5 + 0.5) * (GB - 1))
Print "INT -:"; Int(-((lat * 0.5 + 0.5) * (GB - 1)))
Print "FIX -:"; Fix(-((lat * 0.5 + 0.5) * (GB - 1)))

For k = 0 To 3
    lat = CVS(MKL$(&H3E024120 + k))
    Print Hex$(&H3E024120 + k); " INT"; Int((lat * 0.5 + 0.5) * (GB - 1)); " FIX"; Fix((lat * 0.5 + 0.5) * (GB - 1)); " -INT"; Int(-(lat * 0.5 + 0.5) * (GB - 1)); " -FIX"; Fix(-(lat * 0.5 + 0.5) * (GB - 1))
Next k

lat = CVS(MKL$(&H3E024120))
Print "double literal times SINGLE: INT"; Int(lat * 1022.5 + 0.0000001); " FIX"; Fix(lat * 1022.5 + 0.0000001)
Print "SINGLE variable holding the rounded value: ";
s = (lat * 0.5 + 0.5) * (GB - 1)
Print Int(s); Fix(s); Int(-s); Fix(-s)

d = (lat * 0.5 + 0.5) * (GB - 1)
Print "DOUBLE variable: INT"; Int(d); " FIX"; Fix(d); " -INT"; Int(-d); " -FIX"; Fix(-d)
v = 287.99999999999994#
Print "DOUBLE just below 288: INT"; Int(v); " FIX"; Fix(v); " -INT"; Int(-v); " -FIX"; Fix(-v)
v = 288.00000000000006#
Print "DOUBLE just above 288: INT"; Int(v); " FIX"; Fix(v); " -INT"; Int(-v); " -FIX"; Fix(-v)

s = 287.99997
Print "SINGLE just below 288: INT"; Int(s); " FIX"; Fix(s); " -INT"; Int(-s); " -FIX"; Fix(-s)
s = 0.1
Print "pure SINGLE product: INT"; Int(s * s * 100); " FIX"; Fix(s * s * 100)

Print "CINT:"; CInt((lat * 0.5 + 0.5) * (GB - 1)); " CLNG:"; CLng((lat * 0.5 + 0.5) * (GB - 1))
Print "CINT -:"; CInt(-((lat * 0.5 + 0.5) * (GB - 1))); " CLNG -:"; CLng(-((lat * 0.5 + 0.5) * (GB - 1)))
SYSTEM
