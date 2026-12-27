' LOCK and UNLOCK: only the argument checks happen on Linux; error 52 for a closed file, error 5 for a record below 1, a sequential file ignores the range, a RANDOM and a BINARY file check it
$CONSOLE:ONLY
DIM n AS LONG, s AS LONG, e AS LONG, r AS LONG
ON ERROR GOTO handler
OPEN "lk.tmp" FOR RANDOM AS #1 LEN = 10
OPEN "lk2.tmp" FOR OUTPUT AS #2
OPEN "lk3.tmp" FOR BINARY AS #3
OPEN "lk4.tmp" FOR APPEND AS #5
PRINT "whole"
LOCK #1
LOCK 1
UNLOCK #1
UNLOCK 1
LOCK #2
LOCK #3
LOCK #5
PRINT "record"
LOCK #1, 1
LOCK #1, 1000000
UNLOCK #1, 1
PRINT "range"
LOCK #1, 3 TO 5
LOCK #1, 5 TO 3
LOCK #1, 1 TO 1
UNLOCK #1, 3 TO 5
UNLOCK #1, 5 TO 3
PRINT "below one"
LOCK #1, 0
LOCK #1, -1
LOCK #1, 0 TO 5
LOCK #1, 1 TO 0
LOCK #1, 2 TO -1
UNLOCK #1, 0
UNLOCK #1, -1
UNLOCK #1, 0 TO 5
UNLOCK #1, 1 TO 0
PRINT "binary"
LOCK #3, 7
LOCK #3, 0
LOCK #3, 3 TO 9
LOCK #3, 0 TO 3
UNLOCK #3, 0
UNLOCK #3, 4 TO 9
PRINT "sequential"
LOCK #2, 5
LOCK #2, 0
LOCK #2, 0 TO 3
LOCK #5, -9 TO 3
UNLOCK #2, 0
UNLOCK #5, -1
PRINT "variables"
n = 1: s = 2: e = 4: r = 3
LOCK #n, s TO e
UNLOCK #n, s TO e
LOCK #n, r
UNLOCK n, r + 1
LOCK #n + 1
PRINT "closed"
LOCK #4
LOCK #0
LOCK #256
UNLOCK #4
UNLOCK #4, 5
UNLOCK #0, 0
LOCK #4, 0
CLOSE #1
LOCK #1
UNLOCK #1, 2
PRINT "error first"
LOCK #1, 0
CLOSE
LOCK #2
UNLOCK #3, 3 TO 5
KILL "lk.tmp"
KILL "lk2.tmp"
KILL "lk3.tmp"
KILL "lk4.tmp"
SYSTEM
handler:
PRINT "error"; ERR; "on line"; _ERRORLINE
RESUME NEXT
