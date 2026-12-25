' legacy OPEN "R" with FIELD, LSET, RSET, PUT and GET
$CONSOLE:ONLY
OPEN "R", #1, "olf.dat", 12
FIELD #1, 8 AS a$, 4 AS b$
LSET a$ = "abc"
RSET b$ = "xy"
PUT #1, 1
LSET a$ = "second"
RSET b$ = "z"
PUT #1, 2
GET #1, 1
PRINT "["; a$; "]["; b$; "]"
GET #1, 2
PRINT "["; a$; "]["; b$; "]"
PRINT LOF(1)
CLOSE #1
KILL "olf.dat"
SYSTEM
