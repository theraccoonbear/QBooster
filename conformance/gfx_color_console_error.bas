' COLOR on the console with a value above 255 or negative raises error 5 before anything is written, for the foreground and the background alike; 255 is accepted
$CONSOLE:ONLY
DIM v AS LONG
ON ERROR GOTO h
v = 256
PRINT "fg 256": COLOR v: PRINT "after"
PRINT "bg 256": COLOR 1, v: PRINT "after"
PRINT "bg only 256": COLOR , v: PRINT "after"
PRINT "both": COLOR v, v: PRINT "after"
v = -1
PRINT "fg -1": COLOR v: PRINT "after"
PRINT "bg -1": COLOR 2, v: PRINT "after"
PRINT "bg only -1": COLOR , v: PRINT "after"
v = 100000
PRINT "fg 100000": COLOR v: PRINT "after"
v = 255
PRINT "fg 255": COLOR v: PRINT "after"
PRINT "fg ok, bg bad": COLOR 3, 300: PRINT "after"
PRINT "end"
SYSTEM

h:
PRINT "err"; ERR
RESUME NEXT
