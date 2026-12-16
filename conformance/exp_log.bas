' EXP and LOG: exact results for every argument type, and the error cases (LOG of zero or a negative value is error 5, EXP above its limit is error 6); libm digits: exp_log_libm
$CONSOLE:ONLY
ON ERROR GOTO bad
DIM b AS _BYTE, i AS INTEGER, l AS LONG, q AS _INTEGER64, s AS SINGLE, d AS DOUBLE, f AS _FLOAT
DIM ub AS _UNSIGNED _BYTE, ui AS _UNSIGNED INTEGER, ul AS _UNSIGNED LONG, uq AS _UNSIGNED _INTEGER64, o AS _OFFSET
DIM r AS DOUBLE
PRINT EXP(b); EXP(i); EXP(l); EXP(q); EXP(s); EXP(d); EXP(f); EXP(0); EXP(0.0); EXP(0#); EXP(0##)
PRINT EXP(ub); EXP(ui); EXP(ul); EXP(uq); EXP(o)
b = 1: i = 1: l = 1: q = 1: s = 1: d = 1: f = 1
PRINT LOG(b); LOG(i); LOG(l); LOG(q); LOG(s); LOG(d); LOG(f); LOG(1); LOG(1.0); LOG(1#); LOG(1##)
ub = 1: ui = 1: ul = 1: uq = 1
PRINT LOG(ub); LOG(ui); LOG(ul); LOG(uq)
PRINT LOG(1) + 1; EXP(0) + 1; LOG(1) * 3; EXP(0) * 3
PRINT STR$(EXP(0)); STR$(LOG(1)); LEN(STR$(EXP(0)))
PRINT "LOG errors"
r = LOG(0): PRINT r
r = LOG(-1): PRINT r
r = LOG(-.5!): PRINT r
i = 0: r = LOG(i): PRINT r
l = -3: r = LOG(l): PRINT r
d = 0: r = LOG(d): PRINT r
f = -1: r = LOG(f): PRINT r
PRINT "EXP errors"
s = 88.1: r = EXP(s): PRINT r
d = 710: r = EXP(d): PRINT r
f = 710: r = EXP(f): PRINT r
l = 710: r = EXP(l): PRINT r
l = 1000: r = EXP(l): PRINT r
q = 100000: r = EXP(q): PRINT r
r = EXP(1000): PRINT r
r = EXP(1E+30): PRINT r
PRINT "EXP at and below the limits"
s = 88: r = EXP(s): PRINT (r > 1E+38)
d = 709: r = EXP(d): PRINT (r > 1D+307)
d = -1000: r = EXP(d): PRINT r
s = -1000: r = EXP(s): PRINT r
i = -32768: r = EXP(i): PRINT r
l = -2000000000: r = EXP(l): PRINT r
PRINT "end"
SYSTEM
bad:
PRINT "error"; ERR
RESUME NEXT
