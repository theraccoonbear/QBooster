' Error numbers of WRITE # and INPUT # on closed files, wrong modes and bad file numbers
$CONSOLE:ONLY
ON ERROR GOTO bad
DIM d AS DOUBLE, a AS STRING, i AS INTEGER
d = 5: a = "keep"
PRINT "write to closed": WRITE #1, "x"
PRINT "input from closed": INPUT #1, d
PRINT "input string from closed": INPUT #1, a
PRINT "write file 0": WRITE #0, "x"
PRINT "input file 0": INPUT #0, d
PRINT "write file 300": WRITE #300, 1
OPEN "ie.tmp" FOR OUTPUT AS #1
WRITE #1, "a", 1
PRINT "input from output": INPUT #1, d
PRINT "input string from output": INPUT #1, a
PRINT "write one": WRITE #1, 2
CLOSE #1
OPEN "ie.tmp" FOR INPUT AS #1
PRINT "write to input": WRITE #1, 3
PRINT "read ok": INPUT #1, a, d: PRINT a; d
CLOSE #1
OPEN "ie.tmp" FOR BINARY AS #1
PRINT "write to binary": WRITE #1, 4
PRINT "input from binary": INPUT #1, d
PRINT "input string from binary": INPUT #1, a
CLOSE #1
OPEN "ie.tmp" FOR APPEND AS #1
PRINT "write to append": WRITE #1, "ap", 5
PRINT "input from append": INPUT #1, d
CLOSE #1
PRINT "file number is an expression"
i = 2
OPEN "ie.tmp" FOR INPUT AS #i
INPUT #i, a, d
PRINT a; d
INPUT #i + 0, a
PRINT a
CLOSE #i
PRINT LEN(_READFILE$("ie.tmp"))
KILL "ie.tmp"
PRINT "end"
SYSTEM
bad:
PRINT " ->"; ERR; _ERRORMESSAGE$
RESUME NEXT
