' SCREEN(row, column[, colorflag]) on the console image (_SOURCE at start): the cells stay blank because console output is a stream, with and without colorflag
$CONSOLE:ONLY
PRINT "hello"
PRINT SCREEN(1, 1); SCREEN(1, 1, 1); SCREEN(25, 80); SCREEN(25, 80, 1)
SYSTEM
