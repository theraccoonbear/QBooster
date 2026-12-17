' Probes: _SETBIT, _RESETBIT, _TOGGLEBIT and _READBIT with bit numbers at and beyond 64 and negative, as literals and as variables (libqb shifts 1ull by the LONG bit number).
$CONSOLE:ONLY
DIM n AS LONG, m AS LONG, k AS LONG
n = 64: m = 65: k = -1
PRINT "literal:"; _SETBIT(0, 64); _SETBIT(0, 65); _SETBIT(0, -1); _RESETBIT(3, 64); _TOGGLEBIT(0, 66); _READBIT(1, 64); _READBIT(2, 65); _READBIT(1, -64)
PRINT "variable:"; _SETBIT(0, n); _SETBIT(0, m); _SETBIT(0, k); _RESETBIT(3, n); _TOGGLEBIT(0, n + 2); _READBIT(1, n); _READBIT(2, m); _READBIT(1, -n)
SYSTEM
