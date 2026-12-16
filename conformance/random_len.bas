' OPEN LEN =: RANDOM's default record length of 128, OPEN without FOR, LEN = -1, a rounded LEN, LEN on the other modes, and LEN = 0 or below -1 (error 5)
$CONSOLE:ONLY
ON ERROR GOTO bad
DIM i AS INTEGER
i = 258
OPEN "rl.dat" FOR RANDOM AS #1
PUT #1, 3, i: PRINT "default"; LOF(1); LOC(1); SEEK(1)
SEEK #1, 2: PRINT LOC(1); SEEK(1)
CLOSE #1
KILL "rl.dat"
OPEN "rl.dat" AS #1
PUT #1, 2, i: PRINT "no FOR"; LOF(1); LOC(1); SEEK(1)
CLOSE #1
KILL "rl.dat"
OPEN "rl.dat" FOR RANDOM AS 1 LEN = -1
PUT #1, 2, i: PRINT "-1"; LOF(1); LOC(1); SEEK(1)
CLOSE #1
KILL "rl.dat"
OPEN "rl.dat" FOR RANDOM AS #1 LEN = 2.5
PUT #1, 3, i: PRINT "2.5"; LOF(1); LOC(1); SEEK(1)
CLOSE #1
KILL "rl.dat"
OPEN "rl.dat" FOR RANDOM AS #1 LEN = 3.5
PUT #1, 3, i: PRINT "3.5"; LOF(1); LOC(1); SEEK(1)
CLOSE #1
KILL "rl.dat"
n& = 6
OPEN "rl.dat" AS #1 LEN = n& + 1
PUT #1, 3, i: PRINT "n + 1"; LOF(1); LOC(1); SEEK(1)
CLOSE #1
KILL "rl.dat"
OPEN "rl.dat" FOR BINARY AS #1 LEN = 10
PUT #1, 3, i: PRINT "binary"; LOF(1); LOC(1); SEEK(1)
CLOSE #1
OPEN "rl.dat" FOR INPUT AS #1 LEN = 10
PRINT "input"; LOF(1); LOC(1); SEEK(1)
CLOSE #1
OPEN "rl.dat" FOR APPEND AS #1 LEN = 10
PRINT "append"; LOF(1); LOC(1); SEEK(1)
CLOSE #1
OPEN "rl.dat" FOR OUTPUT AS #1 LEN = 10
PRINT "output"; LOF(1); LOC(1); SEEK(1)
CLOSE #1
PRINT "len 0": OPEN "rl.dat" FOR RANDOM AS #1 LEN = 0
PRINT "len -2": OPEN "rl.dat" FOR RANDOM AS #1 LEN = -2
PRINT "binary len 0": OPEN "rl.dat" FOR BINARY AS #1 LEN = 0
PRINT "input len -5": OPEN "rl.dat" FOR INPUT AS #1 LEN = -5
PRINT "len 0, bad number": OPEN "rl.dat" FOR RANDOM AS #0 LEN = 0
PRINT "still closed": PRINT LOF(1)
OPEN "rl.dat" FOR RANDOM AS #1 LEN = 1
PRINT "open twice": OPEN "rl.dat" FOR RANDOM AS #1 LEN = 0
PRINT "open twice": OPEN "rl.dat" FOR RANDOM AS #1
PRINT LOF(1); LOC(1); SEEK(1)
CLOSE
KILL "rl.dat"
PRINT "end"
SYSTEM
bad:
PRINT " ->"; ERR
RESUME NEXT
