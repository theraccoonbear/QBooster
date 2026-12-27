' legacy OPEN "B", #n, file$: binary GET and PUT at byte positions, with and without a record length
$CONSOLE:ONLY
DIM i AS INTEGER, l AS LONG
OPEN "B", #1, "olb.dat"
i = &H4241: PUT #1, , i
l = &H46454443: PUT #1, , l
a$ = "xyz": PUT #1, 10, a$
PRINT LOF(1); LOC(1); SEEK(1)
CLOSE #1
OPEN "B", #1, "olb.dat", 5
i = 0: GET #1, 1, i: PRINT HEX$(i)
l = 0: GET #1, 3, l: PRINT HEX$(l)
b$ = "123": GET #1, 10, b$: PRINT "["; b$; "]"
PRINT LOF(1); LOC(1); SEEK(1)
CLOSE #1
KILL "olb.dat"
SYSTEM
