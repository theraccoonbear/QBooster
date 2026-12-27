' WIDTH on the console page: only 80 by 25 is accepted, either value may be left out, a value below 1 or no value is error 5, values round, and the third and fourth arguments are ignored
$CONSOLE:ONLY
DIM w AS LONG, h AS LONG
ON ERROR GOTO handler
WIDTH 80
WIDTH 80, 25
WIDTH , 25
WIDTH 80,
WIDTH 80, 25, 0
WIDTH 80, 25, -5, -5
WIDTH 80, 25, 7
WIDTH 80.4, 25.4
WIDTH 79.6, 25
WIDTH 80, 25.4
w = 80: h = 25
WIDTH w, h
WIDTH w
WIDTH , h
PRINT "ok"; CSRLIN; POS(0)
PRINT "none"
WIDTH
PRINT "commas"
WIDTH ,
PRINT "commas2"
WIDTH , ,
PRINT "zero"
WIDTH 0
PRINT "zero rows"
WIDTH 80, 0
PRINT "zero both"
WIDTH 0, 0
PRINT "negative"
WIDTH -1
PRINT "negative rows"
WIDTH 80, -1
PRINT "negative rows only"
WIDTH , -25
PRINT "round to zero"
WIDTH 0.4
PRINT "round down to one"
WIDTH 80, 0.4
PRINT "done"
SYSTEM
handler:
PRINT "error"; ERR; "on line"; _ERRORLINE
RESUME NEXT
