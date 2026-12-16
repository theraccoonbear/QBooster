' BINARY files: GET and PUT of numbers and strings at 1-based byte positions and in sequence; a STRING reads as many bytes as it holds, reads past the end give zeros and set EOF, a PUT past the end leaves zeros
$CONSOLE:ONLY
ON ERROR GOTO bad
DIM i AS INTEGER, l AS LONG, s AS SINGLE, d AS DOUBLE, ub AS _UNSIGNED _BYTE, q AS _INTEGER64
DIM f AS STRING * 3
OPEN "bg.dat" FOR BINARY AS #1
i = &H4241: PUT #1, , i: PRINT LOF(1); LOC(1); SEEK(1)
l = &H44434241: PUT #1, , l: PRINT LOF(1); LOC(1); SEEK(1)
s = 1: PUT #1, 2, s: PRINT LOF(1); LOC(1); SEEK(1)
d = -1: PUT #1, , d: PRINT LOF(1); LOC(1); SEEK(1)
a$ = "xyz": PUT #1, 20, a$: PRINT LOF(1); LOC(1); SEEK(1)
f = "fs": PUT #1, , f: PRINT LOF(1); LOC(1); SEEK(1)
CLOSE #1
dump "bg.dat"

OPEN "bg.dat" FOR BINARY AS #1
GET #1, , ub: PRINT ub; LOC(1); SEEK(1)
GET #1, , s: PRINT s; LOC(1); SEEK(1)
GET #1, , d: PRINT d; LOC(1); SEEK(1)
GET #1, 1, i: PRINT HEX$(i); LOC(1); SEEK(1)
GET #1, 20, f: PRINT "["; f; "]"; LOC(1); SEEK(1)
b$ = "12345": GET #1, 18, b$: PRINT LEN(b$); ASC(MID$(b$, 1, 1)); MID$(b$, 3); LOC(1); SEEK(1); EOF(1)
b$ = "": GET #1, 1, b$: PRINT LEN(b$); LOC(1); SEEK(1); EOF(1)
' past the end: what is there, then zeros; EOF until a position inside the file is set
q = -1: GET #1, 23, q: PRINT HEX$(q); LOC(1); SEEK(1); EOF(1)
l = -1: GET #1, , l: PRINT l; LOC(1); SEEK(1); EOF(1)
b$ = "abcd": GET #1, 24, b$: PRINT LEN(b$); ASC(MID$(b$, 1, 1)); ASC(MID$(b$, 2, 1)); LOC(1); SEEK(1); EOF(1)
GET #1, 26, ub: PRINT ub; LOC(1); SEEK(1); EOF(1)
GET #1, 25, ub: PRINT ub; LOC(1); SEEK(1); EOF(1)
GET #1, 1, ub: PRINT ub; LOC(1); SEEK(1); EOF(1)
' an exact read to the end leaves EOF at 0
b$ = "123": GET #1, 23, b$: PRINT "["; b$; "]"; LOC(1); SEEK(1); EOF(1)
i = 1: PUT #1, 30, i: PRINT LOF(1); LOC(1); SEEK(1); EOF(1)
CLOSE #1
dump "bg.dat"
KILL "bg.dat"
PRINT "end"
SYSTEM
bad:
PRINT " ->"; ERR
RESUME NEXT

SUB dump (f$)
    t$ = _READFILE$(f$)
    PRINT LEN(t$); ":";
    FOR k = 1 TO LEN(t$)
        PRINT " "; RIGHT$("0" + HEX$(ASC(MID$(t$, k, 1))), 2);
    NEXT
    PRINT
END SUB
