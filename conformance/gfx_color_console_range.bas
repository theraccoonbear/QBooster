' COLOR on the console over 0 to 255: the 16 to 31 blink range of SCREEN 0 is an ordinary 8-bit index here, and qb64pe writes each value as given
$CONSOLE:ONLY
DIM i AS INTEGER
FOR i = 0 TO 31
    COLOR i, 31 - i
    PRINT i
NEXT i
COLOR 32, 33
PRINT "32"
COLOR 100, 200
PRINT "100"
COLOR 254, 255
PRINT "255"
COLOR 255
PRINT "255 fg"
COLOR , 255
PRINT "255 bg"
PRINT _DEFAULTCOLOR; _BACKGROUNDCOLOR
SYSTEM
