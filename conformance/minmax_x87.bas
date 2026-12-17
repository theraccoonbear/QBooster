' Probes: _MIN, _MAX, _CLAMP, _ROUND, _CEIL and _CAST where a _FLOAT result or argument needs the x87 long double (values beyond a double's 53 bits).
' requires: x87-long-double
$CONSOLE:ONLY
DIM q AS _INTEGER64, f AS _FLOAT, d AS DOUBLE
q = 9007199254740993: f = 9007199254740992: f = f + 1: d = 1 / 3
PRINT "ceil:"; _CEIL(q); _CEIL(q) - 9007199254740992
PRINT "round:"; _ROUND(f); _ROUND(f + 0.5); _ROUND(f - 0.5)
PRINT "minmax:"; _MAX(q, f) - 9007199254740992; _MIN(f, 1 / 3) - d; _MAX(1 / 3, d) - d
PRINT "clamp:"; _CLAMP(q, f, 0) - 9007199254740992; _CLAMP(1 / 3, 0, d) - d
PRINT "cast:"; _CAST(_FLOAT, q) - 9007199254740992; _CAST(_INTEGER64, f); _CAST(_FLOAT, 1 / 3) - d
SYSTEM
