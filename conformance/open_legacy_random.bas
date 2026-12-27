' legacy OPEN "R", #n, file$ [, reclen]: record length given and defaulted (128), with GET and PUT of numbers and strings
$CONSOLE:ONLY
ON ERROR GOTO bad
DIM i AS INTEGER, l AS LONG
OPEN "R", #1, "olr.dat", 20
i = 258
PUT #1, 3, i
PRINT LOF(1); LOC(1); SEEK(1)
l = 70000
PUT #1, 1, l
PRINT LOF(1); LOC(1); SEEK(1)
i = 0: GET #1, 3, i: PRINT i; LOC(1)
l = 0: GET #1, 1, l: PRINT l; LOC(1)
CLOSE #1
KILL "olr.dat"
OPEN "R", #1, "olr.dat"
i = 7
PUT #1, 2, i
PRINT LOF(1); LOC(1); SEEK(1)
CLOSE #1
KILL "olr.dat"
OPEN "R", #1, "olr.dat", 6
a$ = "abc": PUT #1, 2, a$
PRINT LOF(1)
b$ = "": GET #1, 2, b$
PRINT "["; b$; "]"
CLOSE #1
KILL "olr.dat"
OPEN "R", #1, "olr.dat", 8 * 2 + 4
PUT #1, 2, i
PRINT LOF(1)
CLOSE #1
KILL "olr.dat"
SYSTEM
bad:
PRINT " ->"; ERR
RESUME NEXT
