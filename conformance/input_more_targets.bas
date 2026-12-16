' INPUT # into _UNSIGNED _INTEGER64 and _UNSIGNED _OFFSET (limits, hex, negative and too-large items), into STRING * n array and TYPE elements, LINE INPUT # into them, and an array subscript out of range as an INPUT # target
$CONSOLE:ONLY
TYPE Rec
    f AS STRING * 3
    n AS _UNSIGNED _INTEGER64
    q(1 TO 2) AS LONG
END TYPE
DIM SHARED c AS STRING
DIM uq AS _UNSIGNED _INTEGER64, uo AS _UNSIGNED _OFFSET, fx(1) AS STRING * 4, r AS Rec, a(2) AS INTEGER
DIM s AS STRING, i AS INTEGER
c = CHR$(13) + CHR$(10)
ON ERROR GOTO bad

OPEN "imt.tmp" FOR OUTPUT AS #1
PRINT #1, "18446744073709551615,&HFFFFFFFFFFFFFFFF,0.5,7.5,1E3"
PRINT #1, "-1,after1"
PRINT #1, "18446744073709551616,after2"
PRINT #1, "abcdefg,xy,longer,99"
PRINT #1, "line into element"
PRINT #1, "line into TYPE"
PRINT #1, "5,6,7,8,9"
PRINT #1, "s1,s2,s3"
CLOSE #1

OPEN "imt.tmp" FOR INPUT AS #1
INPUT #1, uq, uo
PRINT uq; uo
INPUT #1, uq, uo, r.n
PRINT uq; uo; r.n
uq = 9
INPUT #1, uq, s
PRINT uq; "["; s; "]"
INPUT #1, s
PRINT "["; s; "]"
uo = 9
INPUT #1, uo, s
PRINT uo; "["; s; "]"
INPUT #1, s
PRINT "["; s; "]"
INPUT #1, fx(0), fx(1), r.f, r.q(2)
PRINT "["; fx(0); "]["; fx(1); "]["; r.f; "]"; r.q(2); LEN(fx(1))
LINE INPUT #1, fx(1)
PRINT "["; fx(1); "]"
LINE INPUT #1, r.f
PRINT "["; r.f; "]"

PRINT "out of range"
a(0) = 1
INPUT #1, a(3)
INPUT #1, i
PRINT a(0); i
INPUT #1, a(1), a(9), a(2)
INPUT #1, i
PRINT a(1); a(2); i
INPUT #1, r.q(3)
INPUT #1, s
PRINT r.q(1); "["; s; "]"
INPUT #1, fx(2)
INPUT #1, s
PRINT "["; s; "]["; fx(0); "]"
CLOSE #1
KILL "imt.tmp"
PRINT "END"
SYSTEM

bad:
PRINT "error"; ERR
RESUME NEXT
