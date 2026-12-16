' LINE INPUT # in a BINARY file, a line ending within two bytes of the end: libqb's file_line_input_string_binary moves to the end and sets EOF (#246)
$CONSOLE:ONLY
ON ERROR GOTO bad
_WRITEFILE "lb.dat", "line one" + CHR$(13) + CHR$(10) + "line two" + CHR$(13) + CHR$(10) + "3"
OPEN "lb.dat" FOR BINARY AS #1
SEEK #1, 12: LINE INPUT #1, c$: PRINT c$; LOC(1); SEEK(1); EOF(1)
CLOSE #1
_WRITEFILE "lb.dat", "a" + CHR$(13) + CHR$(10) + "b"
OPEN "lb.dat" FOR BINARY AS #1
LINE INPUT #1, c$: PRINT c$; LOC(1); EOF(1)
LINE INPUT #1, c$: PRINT c$; LOC(1); EOF(1)
CLOSE #1
KILL "lb.dat"
PRINT "end"
SYSTEM
bad:
PRINT " ->"; ERR
RESUME NEXT
