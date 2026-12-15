' INPUT # and LINE INPUT # into array elements, STRING * n variables and module and SUB variables; MID$ on a STRING * n variable
$CONSOLE:ONLY
DIM SHARED c AS STRING
c = CHR$(13) + CHR$(10)
ON ERROR GOTO bad

SUB Make (nm AS STRING, text AS STRING)
    DIM h AS INTEGER
    h = FREEFILE
    OPEN nm FOR BINARY AS #h
    PUT #h, , text
    CLOSE #h
END SUB

SUB ReadTwo (h AS INTEGER, a AS STRING, x AS SINGLE)
    INPUT #h, a, x
END SUB

DIM arr(1 TO 3) AS DOUBLE, names(0 TO 2) AS STRING, fx AS STRING * 5, fy AS STRING * 3
DIM s AS STRING, i AS INTEGER, v AS SINGLE, ln AS STRING * 8

Make "it1.tmp", "1.5,2.5,3.5" + c + "al,bob,carol" + c + "toolongvalue,xy" + c + "whole line" + c + "short" + c + "x"
OPEN "it1.tmp" FOR INPUT AS #1
FOR i = 1 TO 3
    INPUT #1, arr(i)
NEXT
PRINT arr(1); arr(2); arr(3)
FOR i = 0 TO 2
    INPUT #1, names(i)
NEXT
PRINT names(0); "|"; names(1); "|"; names(2)
INPUT #1, fx, fy
PRINT "["; fx; "]["; fy; "]"; LEN(fx); LEN(fy)
LINE INPUT #1, ln
PRINT "["; ln; "]"; LEN(ln)
LINE INPUT #1, ln
PRINT "["; ln; "]"; LEN(ln)
LINE INPUT #1, fx
PRINT "["; fx; "]"
LINE INPUT #1, fx
PRINT "["; fx; "]"
CLOSE #1

Make "it2.tmp", "name,4.25" + c
OPEN "it2.tmp" FOR INPUT AS #1
ReadTwo 1, s, v
PRINT "["; s; "]"; v
CLOSE #1

Make "it3.tmp", "abc" + c
fx = "12345"
OPEN "it3.tmp" FOR INPUT AS #1
INPUT #1, fx
PRINT "["; fx; "]"
INPUT #1, fx
PRINT "["; fx; "]"
CLOSE #1
OPEN "it3.tmp" FOR INPUT AS #1
LINE INPUT #1, ln
LINE INPUT #1, ln
PRINT "["; ln; "]"
CLOSE #1

PRINT "MID$ on STRING * n"
fx = "abcde"
MID$(fx, 2, 2) = "XY"
PRINT "["; fx; "]"
MID$(fx, 1) = "123456789"
PRINT "["; fx; "]"
MID$(fx, 4) = "z"
PRINT "["; fx; "]"
MID$(fx, 5, 1) = "ABC"
PRINT "["; fx; "]"
MID$(fx, 0, 2) = "QQ"
PRINT "["; fx; "]"
MID$(fx, 9, 1) = "Q"
PRINT "["; fx; "]"
MID$(fx, 2, 0) = "Q"
PRINT "["; fx; "]"
fy = "xy"
MID$(fy, 3) = "pq"
PRINT "["; fy; "]"; LEN(fy)
MID$(fy, 1, 2) = fx
PRINT "["; fy; "]"
MID$(fx, 2, 3) = fx
PRINT "["; fx; "]"
MID$(s, 1, 1) = "Z"
PRINT "["; s; "]"
KILL "it1.tmp": KILL "it2.tmp": KILL "it3.tmp"
SYSTEM
bad:
PRINT "  error"; ERR
RESUME NEXT
