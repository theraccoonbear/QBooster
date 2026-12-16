' INPUT # and LINE INPUT # into strings with an error pending: at the end of the file the target is set to the empty string and error 62 follows, later targets of the statement are not touched, and after a failed subscript nothing is read
$CONSOLE:ONLY
DIM a$(2)
DIM t$, u$, v$
OPEN "f.txt" FOR OUTPUT AS #1
PRINT #1, "only"
PRINT #1, "line two"
PRINT #1, "line three"
CLOSE #1
ON ERROR GOTO h
OPEN "f.txt" FOR INPUT AS #1
t$ = "keept"
LINE INPUT #1, a$(9)
PRINT "1 a0=[" + a$(0) + "]"
LINE INPUT #1, t$
PRINT "2 t=[" + t$ + "]"
INPUT #1, t$, a$(9)
PRINT "3 t=[" + t$ + "] a0=[" + a$(0) + "]"
INPUT #1, a$(9), t$
PRINT "4 t=[" + t$ + "] a0=[" + a$(0) + "]"
t$ = "keept": u$ = "keepu": v$ = "keepv"
INPUT #1, t$, u$, v$
PRINT "5 t=[" + t$ + "] u=[" + u$ + "] v=[" + v$ + "]"
t$ = "keept": u$ = "keepu": v$ = "keepv"
INPUT #1, t$, u$, v$
PRINT "6 t=[" + t$ + "] u=[" + u$ + "] v=[" + v$ + "]"
t$ = "keept": a$(1) = "k1": a$(2) = "k2"
INPUT #1, a$(1), t$, a$(2)
PRINT "7 t=[" + t$ + "] a1=[" + a$(1) + "] a2=[" + a$(2) + "]"
t$ = "keept"
LINE INPUT #1, t$
PRINT "8 t=[" + t$ + "]"
a$(1) = "k1"
LINE INPUT #1, a$(1)
PRINT "9 a1=[" + a$(1) + "]"
LINE INPUT #1, a$(9)
PRINT "10 a0=[" + a$(0) + "]"
CLOSE #1
KILL "f.txt"
SYSTEM
h:
PRINT "err"; ERR
RESUME NEXT
