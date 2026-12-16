' CLS on the console: every method form writes ESC[2J then ESC[1;1H, the method is ignored (out of range too), a background colour first writes ESC[48;5;Nm, and a dest of _CONSOLE clears the console
$CONSOLE:ONLY
DIM m AS LONG
ON ERROR GOTO h
PRINT "none": CLS: PRINT "after"
PRINT "0": CLS 0: PRINT "after"
PRINT "1": CLS 1: PRINT "after"
PRINT "2": CLS 2: PRINT "after"
PRINT "3": CLS 3: PRINT "after"
PRINT "-1": CLS -1: PRINT "after"
m = 100000
PRINT "100000": CLS m: PRINT "after"
PRINT "2.5": CLS 2.5: PRINT "after"
PRINT "bg 4": CLS , 4: PRINT "after"
PRINT "1, bg 5": CLS 1, 5: PRINT "after"
PRINT "7, bg 255": CLS 7, 255: PRINT "after"
PRINT "bg 0": CLS 0, 0: PRINT "after"
PRINT "dest": CLS , , _CONSOLE: PRINT "after"
PRINT "2, dest": CLS 2, , _CONSOLE: PRINT "after"
PRINT "bg 6, dest": CLS , 6, _CONSOLE: PRINT "after"
PRINT "all": CLS 1, 7, _CONSOLE: PRINT "after"
PRINT "dest kept"; _DEST = _CONSOLE
PRINT "end"
SYSTEM

h:
PRINT "err"; ERR
RESUME NEXT
