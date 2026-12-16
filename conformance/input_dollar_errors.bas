' INPUT$(n, [#]f) errors: unopened, closed and out-of-range file numbers, OUTPUT and APPEND files, negative n; the length of the result and the file position afterwards
$CONSOLE:ONLY
ON ERROR GOTO bad
PRINT "unopened": c$ = INPUT$(1, 5): PRINT LEN(c$)
PRINT "unopened #": c$ = INPUT$(3, #5): PRINT LEN(c$)
PRINT "file 0": c$ = INPUT$(1, 0): PRINT LEN(c$)
PRINT "file -1": m = -1: c$ = INPUT$(2, #m): PRINT LEN(c$)
PRINT "unopened n=0": c$ = INPUT$(0, 7): PRINT LEN(c$)
PRINT "unopened n<0": c$ = INPUT$(-1, 7): PRINT LEN(c$)

OPEN "ide.txt" FOR OUTPUT AS #1
PRINT #1, "hello"
PRINT "output": c$ = INPUT$(1, 1): PRINT LEN(c$)
PRINT "output n=0": c$ = INPUT$(0, #1): PRINT LEN(c$)
PRINT "output n<0": c$ = INPUT$(-2, 1): PRINT LEN(c$)
CLOSE #1
PRINT "closed": c$ = INPUT$(1, 1): PRINT LEN(c$)

OPEN "ide.txt" FOR APPEND AS #1
PRINT "append": c$ = INPUT$(2, #1): PRINT LEN(c$)
CLOSE #1

OPEN "ide.txt" FOR BINARY AS #1
PRINT "binary n<0": c$ = INPUT$(-1, 1): PRINT LEN(c$)
PRINT INPUT$(2, 1)
CLOSE #1

OPEN "ide.txt" FOR INPUT AS #1
PRINT "input n<0": c$ = INPUT$(-1, #1): PRINT LEN(c$)
PRINT INPUT$(2, 1)
CLOSE #1

KILL "ide.txt"
PRINT "end"
SYSTEM
bad:
PRINT " ->"; ERR
RESUME NEXT
