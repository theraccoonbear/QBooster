' RANDOM files and strings: a STRING gets a 2-byte length (8 bytes above 32767), STRING * n is stored as is; records too short (error 59), records past the end, and a header that does not fit the record
$CONSOLE:ONLY
ON ERROR GOTO bad
DIM f AS STRING * 4, g AS STRING * 9
OPEN "rs.dat" FOR RANDOM AS #1 LEN = 8
a$ = "abc": PUT #1, 1, a$: PRINT LOF(1); LOC(1); SEEK(1)
a$ = "": PUT #1, , a$: PRINT LOF(1); LOC(1); SEEK(1)
a$ = "123456": PUT #1, , a$: PRINT LOF(1); LOC(1); SEEK(1)
a$ = "1234567": PUT #1, , a$: PRINT LOF(1); LOC(1); SEEK(1)
f = "xy": PUT #1, 5, f: PRINT LOF(1); LOC(1); SEEK(1)
g = "too long": PUT #1, 6, g: PRINT LOF(1); LOC(1); SEEK(1)
CLOSE #1
dump "rs.dat"

OPEN "rs.dat" FOR RANDOM AS #1 LEN = 8
b$ = "old": GET #1, 1, b$: PRINT "["; b$; "]"; LEN(b$); LOC(1); SEEK(1)
GET #1, , b$: PRINT "["; b$; "]"; LEN(b$); LOC(1); SEEK(1)
GET #1, , b$: PRINT "["; b$; "]"; LEN(b$); LOC(1); SEEK(1)
f = "zzzz": GET #1, 5, f: PRINT "["; f; "]"; LOC(1); SEEK(1)
GET #1, 6, b$: PRINT "["; b$; "]"; LEN(b$); LOC(1); SEEK(1); EOF(1)
GET #1, 5, g: PRINT "["; g; "]"; LOC(1); SEEK(1)
f = "zzzz": GET #1, 6, f: PRINT "["; f; "]"; LOC(1); SEEK(1); EOF(1)
' past the end: an empty string and no move; a fixed string gets NULs
b$ = "old": GET #1, 9, b$: PRINT "["; b$; "]"; LEN(b$); LOC(1); SEEK(1); EOF(1)
f = "zzzz": GET #1, 10, f: PRINT "["; f; "]"; LOC(1); SEEK(1); EOF(1)
CLOSE #1

' a partial record: the header is read from what is there, the position moves to the next record
_WRITEFILE "rs.dat", CHR$(3) + CHR$(0) + "abcde" + CHR$(2) + CHR$(0) + "x"
OPEN "rs.dat" FOR RANDOM AS #1 LEN = 7
GET #1, 2, b$: PRINT "["; b$; "]"; LEN(b$); LOC(1); SEEK(1); EOF(1)
CLOSE #1

' a length that does not fit the record: 59, and the position goes back to the record's start
_WRITEFILE "rs.dat", CHR$(9) + CHR$(0) + "abcdef" + CHR$(1) + CHR$(128) + "abcdef"
OPEN "rs.dat" FOR RANDOM AS #1 LEN = 8
b$ = "old": GET #1, 1, b$: PRINT "["; b$; "]"; LOC(1); SEEK(1)
SEEK #1, 2: b$ = "old": GET #1, , b$: PRINT "["; b$; "]"; LOC(1); SEEK(1)
CLOSE #1
' record lengths below 2 cannot hold a STRING
OPEN "rs.dat" FOR RANDOM AS #1 LEN = 1
b$ = "old": GET #1, 1, b$: PRINT "["; b$; "]"; LOC(1); SEEK(1)
a$ = "": PUT #1, 1, a$: PRINT LOF(1); LOC(1); SEEK(1)
f = "q": PUT #1, 1, f: PRINT LOF(1); LOC(1); SEEK(1)
CLOSE #1
KILL "rs.dat"

' a STRING longer than 32767 bytes: an 8-byte header
OPEN "rs.dat" FOR RANDOM AS #1 LEN = 40010
a$ = STRING$(40000, "x") + "end": PUT #1, 1, a$: PRINT LOF(1); LOC(1); SEEK(1)
a$ = STRING$(32767, "y"): PUT #1, 2, a$: PRINT LOF(1); LOC(1); SEEK(1)
a$ = STRING$(32768, "z"): PUT #1, 3, a$: PRINT LOF(1); LOC(1); SEEK(1)
b$ = "": GET #1, 1, b$: PRINT LEN(b$); RIGHT$(b$, 4); LOC(1); SEEK(1)
GET #1, , b$: PRINT LEN(b$); RIGHT$(b$, 2); LOC(1); SEEK(1)
GET #1, , b$: PRINT LEN(b$); RIGHT$(b$, 2); LOC(1); SEEK(1)
CLOSE #1
h$ = _READFILE$("rs.dat")
FOR k = 1 TO 10: PRINT ASC(MID$(h$, k, 1));: NEXT: PRINT
FOR k = 40011 TO 40014: PRINT ASC(MID$(h$, k, 1));: NEXT: PRINT
FOR k = 80021 TO 80030: PRINT ASC(MID$(h$, k, 1));: NEXT: PRINT
KILL "rs.dat"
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
