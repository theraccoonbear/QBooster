' RESET closes every open file; the numbers are free afterwards and a closed file is error 52
$CONSOLE:ONLY
DIM c AS STRING
ON ERROR GOTO handler
RESET
PRINT "none open"
OPEN "r1.tmp" FOR OUTPUT AS #1
OPEN "r2.tmp" FOR OUTPUT AS #2
PRINT #1, "x"
PRINT FREEFILE
RESET
PRINT FREEFILE
PRINT "reset"
PRINT #1, "y"
PRINT #2, "y"
CLOSE #1
OPEN "r1.tmp" FOR INPUT AS #1
LINE INPUT #1, c
PRINT "["; c; "]"
RESET
RESET
PRINT EOF(1)
PRINT "twice"
KILL "r1.tmp"
KILL "r2.tmp"
SYSTEM
handler:
PRINT "error"; ERR; "on line"; _ERRORLINE
RESUME NEXT
