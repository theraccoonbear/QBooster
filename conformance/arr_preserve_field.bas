' Probes REDIM _PRESERVE on a STRING array whose elements FIELD bound to a file: a kept element has its text, but LSET no longer reaches the record buffer through it; no GET after the REDIM, since qb64pe's field_free leaves the count of bound strings as it was and the next field_update reads past them
$CONSOLE:ONLY
DEFLNG A-Z
f$ = "arr_preserve_field.tmp"
OPEN f$ FOR RANDOM AS #1 LEN = 9
REDIM a(1 TO 3) AS STRING
FIELD #1, 3 AS a(1), 3 AS a(2), 3 AS a(3)
LSET a(1) = "one": LSET a(2) = "two": LSET a(3) = "thr"
PUT #1, 1
Show "bound"
REDIM _PRESERVE a(1 TO 5) AS STRING
Show "grown"
LSET a(1) = "ONE": LSET a(2) = "x": a(3) = "longer than its field"
Show "stored"
PUT #1, 2
REDIM _PRESERVE a(1 TO 2) AS STRING
Show "shrunk"
PUT #1, 3
CLOSE #1
OPEN f$ FOR BINARY AS #1
r$ = SPACE$(LOF(1))
GET #1, , r$
PRINT "file: ["; r$; "]"
CLOSE #1
KILL f$
SYSTEM

SUB Show (what$)
    SHARED a() AS STRING
    PRINT what$; ":";
    FOR i = LBOUND(a) TO UBOUND(a): PRINT " ["; a(i); "]";: NEXT
    PRINT
END SUB
