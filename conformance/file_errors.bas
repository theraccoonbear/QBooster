' Error numbers and messages for failed OPEN, KILL, MKDIR, CLOSE, PRINT #, LINE INPUT # and EOF
$CONSOLE:ONLY
ON ERROR GOTO bad
PRINT "open missing for input": OPEN "missing.txt" FOR INPUT AS #1
PRINT "open in missing dir": OPEN "nodir/x.txt" FOR OUTPUT AS #1
PRINT "open empty name": OPEN "" FOR OUTPUT AS #1
PRINT "open bad number": OPEN "x.txt" FOR OUTPUT AS #0
OPEN "x.txt" FOR OUTPUT AS #1
PRINT "open twice": OPEN "y.txt" FOR OUTPUT AS #1
PRINT "line input on output": LINE INPUT #1, s$
CLOSE #1
PRINT "print to closed": PRINT #1, "x"
PRINT "close unopened": CLOSE #5
PRINT "eof unopened": PRINT EOF(5)
PRINT "lof unopened": PRINT LOF(5)
OPEN "x.txt" FOR INPUT AS #1
PRINT "print to input": PRINT #1, "x"
PRINT "read past end": LINE INPUT #1, s$
CLOSE #1
PRINT "kill missing": KILL "missing.txt"
PRINT "kill dir": MKDIR "d": KILL "d"
PRINT "mkdir existing": MKDIR "d"
PRINT "mkdir in missing": MKDIR "nodir/d"
PRINT "readfile missing": PRINT LEN(_READFILE$("missing.txt"))
PRINT "end"
SYSTEM
bad:
PRINT " ->"; ERR; _ERRORMESSAGE$
RESUME NEXT
