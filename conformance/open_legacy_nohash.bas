' legacy OPEN with the # before the file number left out, and with an expression as the file number
$CONSOLE:ONLY
DIM n AS INTEGER
n = 2
OPEN "O", 1, "olh.txt"
PRINT #1, "no hash"
CLOSE 1
OPEN "I", n - 1, "olh.txt"
LINE INPUT #1, a$
PRINT "["; a$; "]"
CLOSE #1
OPEN "A", n + 1, "olh.txt"
PRINT #3, "three"
PRINT FREEFILE
CLOSE
OPEN "I", #n, "olh.txt"
LINE INPUT #2, a$: PRINT "["; a$; "]"
LINE INPUT #2, a$: PRINT "["; a$; "]"
CLOSE
KILL "olh.txt"
SYSTEM
