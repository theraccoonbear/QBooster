' WIDTH #file is error 5 for every file number and form, and the file is left as it was
$CONSOLE:ONLY
DIM a AS STRING, n AS LONG
ON ERROR GOTO handler
OPEN "widthf.tmp" FOR OUTPUT AS #1
WIDTH #1, 10
PRINT #1, "abcdefghijklmnopqrstuvwxyz"
WIDTH #1, 255
PRINT #1, "after255"
WIDTH #1, 0
WIDTH #1, 256
WIDTH #1, -1
WIDTH #1
WIDTH #7, 10
n = 1
WIDTH #n, n + 4
WIDTH #1, 5, 6
CLOSE
OPEN "widthf.tmp" FOR INPUT AS #1
DO UNTIL EOF(1)
    LINE INPUT #1, a
    PRINT a
LOOP
CLOSE
KILL "widthf.tmp"
SYSTEM
handler:
PRINT "error"; ERR; "on line"; _ERRORLINE
RESUME NEXT
