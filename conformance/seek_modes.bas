' SEEK statement and SEEK function, LOC and EOF in BINARY, RANDOM, INPUT, OUTPUT and APPEND files: 1-based positions, record numbers in RANDOM, LOC per mode, writes after SEEK
$CONSOLE:ONLY
ON ERROR GOTO bad
_WRITEFILE "sk.dat", "line one" + CHR$(13) + CHR$(10) + "line two" + CHR$(13) + CHR$(10) + "3"
OPEN "sk.dat" FOR BINARY AS #1
PRINT "binary"; LOC(1); SEEK(1); EOF(1); LOF(1)
SEEK #1, 6: PRINT LOC(1); SEEK(1); EOF(1)
c$ = INPUT$(3, 1): PRINT c$; LOC(1); SEEK(1); EOF(1)
SEEK 1, 2.5: PRINT LOC(1); SEEK(1)
SEEK #1, 3.5: PRINT LOC(1); SEEK(1)
SEEK #1, 21: PRINT LOC(1); SEEK(1); EOF(1)
c$ = INPUT$(1, 1): PRINT LEN(c$); LOC(1); SEEK(1); EOF(1)
SEEK #1, 30: PRINT LOC(1); SEEK(1); EOF(1)
SEEK #1, 22: PRINT LOC(1); SEEK(1); EOF(1)
SEEK #1, 21: PRINT LOC(1); SEEK(1); EOF(1)
SEEK #1, 2: LINE INPUT #1, c$: PRINT c$; LOC(1); SEEK(1); EOF(1)
CLOSE #1

OPEN "sk.dat" FOR RANDOM AS #1 LEN = 4
PRINT "random"; LOC(1); SEEK(1); EOF(1)
SEEK #1, 3: PRINT LOC(1); SEEK(1)
GET #1, , i%: PRINT HEX$(i%); LOC(1); SEEK(1)
SEEK #1, 6: GET #1, , l&: PRINT HEX$(l&); LOC(1); SEEK(1); EOF(1)
SEEK #1, 6: PRINT LOC(1); SEEK(1); EOF(1)
SEEK #1, 9: PRINT LOC(1); SEEK(1); EOF(1)
SEEK #1, 2: PRINT LOC(1); SEEK(1); EOF(1)
CLOSE #1

OPEN "sk.dat" FOR INPUT AS #1
PRINT "input"; LOC(1); SEEK(1); EOF(1)
SEEK #1, 11: LINE INPUT #1, c$: PRINT c$; LOC(1); SEEK(1); EOF(1)
SEEK #1, 6: INPUT #1, c$: PRINT c$; LOC(1); SEEK(1); EOF(1)
SEEK #1, 21: PRINT LOC(1); SEEK(1); EOF(1)
SEEK #1, 20: PRINT LOC(1); SEEK(1); EOF(1)
INPUT #1, n: PRINT n; LOC(1); SEEK(1); EOF(1)
SEEK #1, 1: PRINT LOC(1); SEEK(1); EOF(1)
CLOSE #1
_WRITEFILE "sk.dat", STRING$(300, "a")
OPEN "sk.dat" FOR INPUT AS #1
SEEK #1, 129: PRINT LOC(1); SEEK(1)
SEEK #1, 130: PRINT LOC(1); SEEK(1)
SEEK #1, 257: PRINT LOC(1); SEEK(1)
CLOSE #1

OPEN "sk.dat" FOR OUTPUT AS #1
PRINT "output"; LOC(1); SEEK(1); LOF(1)
PRINT #1, "abcdefgh"
PRINT LOC(1); SEEK(1); LOF(1)
SEEK #1, 3: PRINT #1, "XY";: PRINT LOC(1); SEEK(1); LOF(1)
SEEK #1, 20: PRINT #1, "Z";: PRINT LOC(1); SEEK(1); LOF(1)
SEEK #1, 2: WRITE #1, 1: PRINT LOC(1); SEEK(1); LOF(1)
CLOSE #1
dump "sk.dat"

OPEN "sk.dat" FOR APPEND AS #1
PRINT "append"; LOC(1); SEEK(1); LOF(1)
SEEK #1, 2: PRINT LOC(1); SEEK(1); LOF(1)
PRINT #1, "Q";: PRINT LOC(1); SEEK(1); LOF(1)
SEEK #1, 200: PRINT LOC(1); SEEK(1); LOF(1)
PRINT #1, "R";: PRINT LOC(1); SEEK(1); LOF(1)
CLOSE #1
dump "sk.dat"
KILL "sk.dat"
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
