' The ',' separator in a $CONSOLE:ONLY program, and long lines
$CONSOLE:ONLY
PRINT "a", "b", "c"
PRINT "abcdefghijklm", "z"
PRINT "abcdefghijklmn", "z"
PRINT "abcdefghijklmno", "z"
PRINT 1, 2, 3
PRINT -1, -2
PRINT "x",
PRINT "y"
PRINT ,
PRINT , "lead"
PRINT ; "semi"
PRINT "trail",
PRINT
PRINT "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
PRINT "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"; 12345; 67890
SYSTEM
