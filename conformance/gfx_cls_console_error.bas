' CLS on the console with a background above 255 or negative raises error 5 from the COLOR step and still writes ESC[2J but not ESC[1;1H; an invalid dest raises error 258 and clears nothing
$CONSOLE:ONLY
DIM v AS LONG, d AS LONG
ON ERROR GOTO h
v = 256
PRINT "bg 256": CLS , v: PRINT "after"
PRINT "1, bg 256": CLS 1, v: PRINT "after"
v = -1
PRINT "bg -1": CLS , v: PRINT "after"
PRINT "bg 300 lit": CLS 2, 300: PRINT "after"
PRINT "bg 256, dest": CLS , 256, _CONSOLE: PRINT "after"
d = -50
PRINT "dest -50": CLS , , d: PRINT "after"
PRINT "dest -50, bg": CLS 1, 4, d: PRINT "after"
PRINT "dest -50, bg 256": CLS 1, 256, d: PRINT "after"
PRINT "dest kept"; _DEST = _CONSOLE
PRINT "end"
SYSTEM

h:
PRINT "err"; ERR
RESUME NEXT
