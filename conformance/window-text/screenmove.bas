' _SCREENMOVE: the window's place, for x, y and _MIDDLE, once the window is open and before; an argument that raises an error leaves it
' args: xy | middle | early | early_middle | negative | twice | size | error
' place: yes
DIM a(3) AS LONG, k AS LONG
k = 99
ON ERROR GOTO oops
IF COMMAND$ = "early" THEN _SCREENMOVE 120, 90
IF COMMAND$ = "early_middle" THEN _SCREENMOVE 7, 9: _SCREENMOVE _MIDDLE
SCREEN 0
COLOR 14, 1
CLS
PRINT "window place "; COMMAND$
_DELAY 0.5
SELECT CASE COMMAND$
    CASE "xy": _SCREENMOVE 200, 150
    CASE "middle": _SCREENMOVE _MIDDLE
    CASE "negative": _SCREENMOVE -30, -40
    CASE "twice": _SCREENMOVE _MIDDLE: _SCREENMOVE 33.5, 44.6
    CASE "error"
        _SCREENMOVE 60, 70
        _DELAY 0.3
        _SCREENMOVE a(k), 300
        _SCREENMOVE 300, a(k)
    CASE "size"
        SCREEN _NEWIMAGE(320, 200, 32)
        LINE (10, 10)-(100, 100), _RGB32(200, 100, 50), BF
        _DELAY 0.5
        _SCREENMOVE _MIDDLE
END SELECT
_DELAY 0.5
OPEN "ready" FOR OUTPUT AS #9
CLOSE #9
t! = TIMER
DO WHILE NOT _FILEEXISTS("done") AND TIMER - t! < 40
    _LIMIT 50
LOOP
SYSTEM
oops:
RESUME NEXT
