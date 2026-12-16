' GET, PUT, SEEK, SEEK() and LOC errors and their order: file not open 52, bad file mode 54, bad record length 59 (before the record number), bad record number 63; the text statements on a RANDOM file (54)
$CONSOLE:ONLY
ON ERROR GOTO bad
DIM i AS INTEGER, q AS _INTEGER64
PRINT "closed get": GET #3, 1, i
PRINT "closed put": PUT #3, , i
PRINT "zero put": PUT #0, , i
PRINT "negative get": GET #-1, , i
PRINT "closed seek": SEEK #3, 1
PRINT "closed seek()": PRINT SEEK(3)
PRINT "closed loc": PRINT LOC(3)
PRINT "zero loc": PRINT LOC(0)
PRINT "closed lof": PRINT LOF(3)
PRINT "closed eof": PRINT EOF(3)

_WRITEFILE "re.dat", "abcdefgh"
OPEN "re.dat" FOR INPUT AS #1
PRINT "input get": GET #1, 1, i
PRINT "input put": PUT #1, , i
PRINT "input get 0": GET #1, 0, i
PRINT "input seek 0": SEEK #1, 0
PRINT LOC(1); SEEK(1)
CLOSE #1
OPEN "re.dat" FOR OUTPUT AS #1
PRINT "output get": GET #1, , i
PRINT "output put": PUT #1, 1, i
a$ = "s": PRINT "output put$": PUT #1, 1, a$
CLOSE #1
OPEN "re.dat" FOR APPEND AS #1
PRINT "append put": PUT #1, , i
PRINT "append get$": GET #1, , a$
CLOSE #1

_WRITEFILE "re.dat", "abcdefgh"
OPEN "re.dat" FOR RANDOM AS #1 LEN = 4
PRINT "get 0": i = 7: GET #1, 0, i: PRINT i
PRINT "get -1": GET #1, -1, i
PRINT "put 0": PUT #1, 0, i
PRINT "put$ 0": a$ = "x": PUT #1, 0, a$
PRINT "get$ 0": GET #1, 0, a$
PRINT "seek 0": SEEK #1, 0
PRINT "seek -3": SEEK #1, -3
PRINT LOC(1); SEEK(1)
PRINT "get 8 bytes": q = 5: GET #1, 1, q: PRINT q
PRINT "get 8 bytes, record 0": GET #1, 0, q
PRINT "put 8 bytes, record 0": PUT #1, 0, q
PRINT "put$ too long, record 0": a$ = "abc": PUT #1, 0, a$
PRINT LOC(1); SEEK(1); LOF(1)
PRINT "print": PRINT #1, "x"
PRINT "write": WRITE #1, 1
PRINT "input": INPUT #1, a$
PRINT "line input": LINE INPUT #1, a$
PRINT "input$": a$ = INPUT$(1, 1)
PRINT LOC(1); SEEK(1); LOF(1); EOF(1)
CLOSE #1

OPEN "re.dat" FOR BINARY AS #1
PRINT "binary get 0": GET #1, 0, i
PRINT "binary put -1": PUT #1, -1, i
PRINT "binary seek 0": SEEK #1, 0
PRINT "binary get$ 0": GET #1, 0, a$
PRINT LOC(1); SEEK(1)
CLOSE #1
KILL "re.dat"
PRINT "end"
SYSTEM
bad:
PRINT " ->"; ERR
RESUME NEXT
