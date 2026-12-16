' COLOR on the console with PRINT, CLS, LOCATE, semicolons, commas and PRINT USING: where the escape sequence falls in the output stream, and what CLS writes after a colour is set
$CONSOLE:ONLY
COLOR 9
PRINT "a";
COLOR 10
PRINT "b", "c";
COLOR 11, 4
PRINT "d"
PRINT USING "##"; 5
COLOR 12
CLS
PRINT "after cls"
COLOR 13, 5
CLS
PRINT "after cls with bg"
COLOR , 6
CLS
PRINT "after cls bg only"
COLOR 14
LOCATE 1, 1
PRINT "after locate"
COLOR 1
COLOR 2
COLOR 3
PRINT
PRINT "end"
SYSTEM
