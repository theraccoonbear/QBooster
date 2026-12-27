' _SCREENMOVE (x, y, _MIDDLE, an argument that raises an error), _SCREENICON (statement and function) and _SCREENEXISTS in a console program: no window to act on, no error
$CONSOLE:ONLY
DIM a(3) AS LONG, k AS LONG, x AS LONG, y AS LONG
ON ERROR GOTO oops
k = 99
tag$ = "exists": PRINT _SCREENEXISTS; _SCREENEXISTS * 10; -_SCREENEXISTS; NOT _SCREENEXISTS
PRINT _SCREENEXISTS * 100000; _SCREENEXISTS / 4; _SCREENEXISTS + 2147483647
IF _SCREENEXISTS THEN PRINT "a window" ELSE PRINT "no window"
tag$ = "move x, y": _SCREENMOVE 20, 30
tag$ = "move expressions": x = 40: y = 50: _SCREENMOVE x + 1, y * 2
tag$ = "move singles": _SCREENMOVE 10.5, 11.5
tag$ = "move negative": _SCREENMOVE -5, -6
tag$ = "move _MIDDLE": _SCREENMOVE _MIDDLE
tag$ = "move outside LONG": _SCREENMOVE 4294967396, -1D+15: _SCREENMOVE 1E+30, 1
PRINT "moved"
tag$ = "move x error": _SCREENMOVE a(k), 1
tag$ = "move y error": _SCREENMOVE 1, a(k)
tag$ = "icon": _SCREENICON
tag$ = "icon function": PRINT "icon"; _SCREENICON; _SCREENICON + 1
IF _SCREENICON THEN PRINT "minimised" ELSE PRINT "not minimised"
PRINT "end"
SYSTEM
oops:
PRINT tag$; ": error"; ERR
RESUME NEXT
