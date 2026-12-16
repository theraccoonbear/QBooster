' INPUT$ with SEEK and LOC: the position after reads in BINARY and INPUT files, SEEK before a read, and a RANDOM file (error)
$CONSOLE:ONLY
ON ERROR GOTO bad
_WRITEFILE "ids.bin", "abcdef" + CHR$(13) + CHR$(10) + "gh"
OPEN "ids.bin" FOR BINARY AS #1
PRINT LOC(1); SEEK(1)
c$ = INPUT$(2, #1)
PRINT c$; LOC(1); SEEK(1)
c$ = INPUT$(3, 1)
PRINT c$; LOC(1); SEEK(1)
SEEK #1, 2
c$ = INPUT$(2, 1)
PRINT c$; LOC(1); SEEK(1)
SEEK #1, 9
c$ = INPUT$(5, 1)
PRINT LEN(c$); LOC(1); SEEK(1); EOF(1)
SEEK #1, 20
c$ = INPUT$(2, 1)
PRINT LEN(c$); LOC(1); SEEK(1); EOF(1)
CLOSE #1

OPEN "ids.bin" FOR INPUT AS #1
PRINT LOC(1); SEEK(1)
c$ = INPUT$(2, #1)
PRINT c$; LOC(1); SEEK(1)
c$ = INPUT$(4, 1)
PRINT c$; LOC(1); SEEK(1)
SEEK #1, 3
c$ = INPUT$(2, 1)
PRINT c$; LOC(1); SEEK(1)
CLOSE #1

OPEN "ids.bin" FOR RANDOM AS #1 LEN = 4
PRINT "random": c$ = INPUT$(2, 1): PRINT LEN(c$)
PRINT "random #": c$ = INPUT$(1, #1): PRINT LEN(c$)
CLOSE #1

KILL "ids.bin"
PRINT "end"
SYSTEM
bad:
PRINT " ->"; ERR
RESUME NEXT
