' EXP and LOG: results whose digits come from the C math library, per argument type (result types: SINGLE for SINGLE and 16-bit integers, _FLOAT for EXP of the rest; LOG DOUBLE for 32-bit integers, SINGLE for 16-bit)
' requires: glibc-libm
$CONSOLE:ONLY
ON ERROR GOTO bad
DIM b AS _BYTE, i AS INTEGER, l AS LONG, q AS _INTEGER64, s AS SINGLE, d AS DOUBLE, f AS _FLOAT
DIM ub AS _UNSIGNED _BYTE, ui AS _UNSIGNED INTEGER, ul AS _UNSIGNED LONG, uq AS _UNSIGNED _INTEGER64, o AS _OFFSET
b = 2: i = 2: l = 2: q = 2: s = 2: d = 2: f = 2: ub = 2: ui = 2: ul = 2: uq = 2: o = 2
PRINT EXP(b); EXP(i); EXP(l); EXP(q); EXP(s); EXP(d); EXP(f)
PRINT EXP(ub); EXP(ui); EXP(ul); EXP(uq); EXP(o)
PRINT EXP(1); EXP(1.5); EXP(1#); EXP(-1); EXP(-s); EXP(-d / 3); EXP(-0.5!)
PRINT LOG(b); LOG(i); LOG(l); LOG(q); LOG(s); LOG(d); LOG(f)
PRINT LOG(ub); LOG(ui); LOG(ul); LOG(uq)
PRINT LOG(10); LOG(.5); LOG(2#); LOG(1E+300); LOG(1E-300); LOG(d / 3)
y# = EXP(1): PRINT y#
y# = EXP(1#): PRINT y#
y# = LOG(2): PRINT y#
y# = LOG(2#): PRINT y#
y## = EXP(1#): PRINT y##
y## = LOG(2##): PRINT y##
PRINT EXP(88); EXP(88.02968!)
PRINT EXP(709.78#); EXP(709#); EXP(-87); EXP(-745)
PRINT EXP(709)
PRINT EXP(LOG(2)); LOG(EXP(2)); EXP(2) * 2; LOG(2) / LOG(10)
SYSTEM
bad:
PRINT "error"; ERR
RESUME NEXT
