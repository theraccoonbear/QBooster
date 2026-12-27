' legacy OPEN with lowercase mode letters o, a, i, r and b
$CONSOLE:ONLY
OPEN "o", #1, "oll.txt"
PRINT #1, "one"
CLOSE #1
OPEN "a", #1, "oll.txt"
PRINT #1, "two"
CLOSE #1
OPEN "i", #1, "oll.txt"
LINE INPUT #1, a$: PRINT "["; a$; "]"
LINE INPUT #1, a$: PRINT "["; a$; "]"
CLOSE #1
KILL "oll.txt"
DIM n AS INTEGER
OPEN "r", #1, "oll.dat", 4
n = 5: PUT #1, 2, n
PRINT LOF(1)
n = 0: GET #1, 2, n: PRINT n
CLOSE #1
KILL "oll.dat"
OPEN "b", #1, "oll.dat"
n = 9: PUT #1, , n
PRINT LOF(1)
CLOSE #1
KILL "oll.dat"
SYSTEM
