' LOCATE on the console: only a form with both row and column writes ESC[row;colH, with no range check; any other form writes nothing; cursor, start and stop are ignored, out of range too, and nothing raises an error
$CONSOLE:ONLY
DIM r AS LONG, c AS LONG
ON ERROR GOTO h
PRINT "3,7": LOCATE 3, 7: PRINT "after"
PRINT "row": LOCATE 3: PRINT "after"
PRINT "col": LOCATE , 7: PRINT "after"
PRINT "none": LOCATE: PRINT "after"
PRINT "3,7,1": LOCATE 3, 7, 1: PRINT "after"
PRINT "3,7,0": LOCATE 3, 7, 0: PRINT "after"
PRINT "3,7,0,4,7": LOCATE 3, 7, 0, 4, 7: PRINT "after"
PRINT "3,7,,4,7": LOCATE 3, 7, , 4, 7: PRINT "after"
PRINT "3,7,,4": LOCATE 3, 7, , 4: PRINT "after"
PRINT "3,7,,,7": LOCATE 3, 7, , , 7: PRINT "after"
PRINT ",,1": LOCATE , , 1: PRINT "after"
PRINT ",,,4,7": LOCATE , , , 4, 7: PRINT "after"
PRINT "3,,1": LOCATE 3, , 1: PRINT "after"
PRINT ",7,0": LOCATE , 7, 0: PRINT "after"
PRINT "0,0": LOCATE 0, 0: PRINT "after"
PRINT "26,81": LOCATE 26, 81: PRINT "after"
PRINT "100,200": LOCATE 100, 200: PRINT "after"
r = -1: c = -5
PRINT "-1,-5": LOCATE r, c: PRINT "after"
r = 2147483647: c = -2147483647 - 1
PRINT "long range": LOCATE r, c: PRINT "after"
PRINT "2.5,3.5": LOCATE 2.5, 3.5: PRINT "after"
PRINT "1,1,5": LOCATE 1, 1, 5: PRINT "after"
PRINT "1,1,-1": LOCATE 1, 1, -1: PRINT "after"
PRINT "1,1,0,40,50": LOCATE 1, 1, 0, 40, 50: PRINT "after"
PRINT "1,1,0,-1,-1": LOCATE 1, 1, 0, -1, -1: PRINT "after"
PRINT ",,9,99,99": LOCATE , , 9, 99, 99: PRINT "after"
PRINT "mid";: LOCATE 5, 5: PRINT "x";: LOCATE 6, 1: PRINT "y"
PRINT "end"
SYSTEM

h:
PRINT "err"; ERR
RESUME NEXT
