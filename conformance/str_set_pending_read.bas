' READ into strings with an error pending: past the end of DATA the target is set to the empty string (qbs_set stores even with an error pending), and after a failed subscript nothing is read
$CONSOLE:ONLY
DIM n(2) AS INTEGER
DIM a$(2)
DIM t$, u$, v$
DATA "d1", "d2"
ON ERROR GOTO h
t$ = "keept": u$ = "keepu": v$ = "keepv"
READ t$, u$, v$
PRINT "1 t=[" + t$ + "] u=[" + u$ + "] v=[" + v$ + "]"
t$ = "keept": u$ = "keepu": v$ = "keepv"
READ t$, u$, v$
PRINT "2 t=[" + t$ + "] u=[" + u$ + "] v=[" + v$ + "]"
RESTORE
a$(1) = "k1": a$(2) = "k2"
READ a$(1), a$(2), t$, a$(0)
PRINT "3 a0=[" + a$(0) + "] a1=[" + a$(1) + "] a2=[" + a$(2) + "] t=[" + t$ + "]"
RESTORE
t$ = "keept"
READ n(9), t$
PRINT "4 t=[" + t$ + "]"
READ a$(9), t$
PRINT "5 t=[" + t$ + "] a0=[" + a$(0) + "]"
READ t$, a$(9)
PRINT "6 t=[" + t$ + "] a0=[" + a$(0) + "]"
READ t$
PRINT "7 t=[" + t$ + "]"
t$ = "keept"
READ t$
PRINT "8 t=[" + t$ + "]"
SYSTEM
h:
PRINT "err"; ERR
RESUME NEXT
