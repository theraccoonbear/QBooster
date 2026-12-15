' INPUT # into every numeric type: signs, decimals, exponents, hex/octal/binary, spaces, rounding to integer types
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

DIM i AS INTEGER, l AS LONG, q AS _INTEGER64, s AS SINGLE, d AS DOUBLE, x AS _FLOAT
DIM h AS INTEGER, n AS INTEGER

Make "in1.tmp", "1,2,3,4,5,6" + c + "-1,-2,-3,-4,-5,-6" + c + " 7 , 8 , 9 , 1.5 , 2.5 , 3.5 " + c + "+7,+8,+9,+1.5,+2.5,+3.5" + c + "0,0,0,0,0,0" + c
h = FREEFILE
OPEN "in1.tmp" FOR INPUT AS #h
DO WHILE NOT EOF(h)
    INPUT #h, i, l, q, s, d, x
    PRINT i; l; q; s; d; x
LOOP
CLOSE #h

Make "in2.tmp", "1.5,2.5,3.5,-1.5,-2.5,-3.5,0.5,-0.5,0.49,0.51" + c
h = FREEFILE
OPEN "in2.tmp" FOR INPUT AS #h
PRINT "to INTEGER:";
FOR n = 1 TO 10
    INPUT #h, i
    PRINT i;
NEXT
PRINT
CLOSE #h
OPEN "in2.tmp" FOR INPUT AS #h
PRINT "to LONG:";
FOR n = 1 TO 10
    INPUT #h, l
    PRINT l;
NEXT
PRINT
CLOSE #h
OPEN "in2.tmp" FOR INPUT AS #h
PRINT "to _INTEGER64:";
FOR n = 1 TO 10
    INPUT #h, q
    PRINT q;
NEXT
PRINT
CLOSE #h
OPEN "in2.tmp" FOR INPUT AS #h
PRINT "to SINGLE:";
FOR n = 1 TO 10
    INPUT #h, s
    PRINT s;
NEXT
PRINT
CLOSE #h

Make "in3.tmp", "1e2,1E+2,1d2,1D-2,.5,-.5,5.,1e,1E-2,12e+1,3.14159265358979,0.1,1234567.891,1e300,1e-300" + c
OPEN "in3.tmp" FOR INPUT AS #h
PRINT "doubles:";
FOR n = 1 TO 15
    INPUT #h, d
    PRINT d;
NEXT
PRINT
CLOSE #h
OPEN "in3.tmp" FOR INPUT AS #h
PRINT "singles:";
FOR n = 1 TO 13
    INPUT #h, s
    PRINT s;
NEXT
PRINT
CLOSE #h
OPEN "in3.tmp" FOR INPUT AS #h
PRINT "floats:";
FOR n = 1 TO 15
    INPUT #h, x
    PRINT x;
NEXT
PRINT
CLOSE #h

Make "in4.tmp", "&HFF,&hff,&H7FFF,&H10,&O17,&o777,&B101,&b1111,&H0,&H1F" + c
OPEN "in4.tmp" FOR INPUT AS #h
PRINT "radix to LONG:";
FOR n = 1 TO 10
    INPUT #h, l
    PRINT l;
NEXT
PRINT
CLOSE #h
OPEN "in4.tmp" FOR INPUT AS #h
PRINT "radix to DOUBLE:";
FOR n = 1 TO 10
    INPUT #h, d
    PRINT d;
NEXT
PRINT
CLOSE #h
OPEN "in4.tmp" FOR INPUT AS #h
PRINT "radix to _INTEGER64:";
FOR n = 1 TO 10
    INPUT #h, q
    PRINT q;
NEXT
PRINT
CLOSE #h

Make "in5.tmp", "9223372036854775807,-9223372036854775808,123456789012,-1,0,1234567890123456789,100,5,6" + c
OPEN "in5.tmp" FOR INPUT AS #h
PRINT "int64:";
FOR n = 1 TO 9
    INPUT #h, q
    PRINT q;
NEXT
PRINT
CLOSE #h

Make "in6.tmp", "32767,-32768,32767.4,-32768.4,2147483647,-2147483648,2147483647.4,2147483648.4" + c
OPEN "in6.tmp" FOR INPUT AS #h
PRINT "integer limits:";
INPUT #h, i
PRINT i;
INPUT #h, i
PRINT i;
INPUT #h, i
PRINT i;
INPUT #h, i
PRINT i;
CLOSE #h
OPEN "in6.tmp" FOR INPUT AS #h
FOR n = 1 TO 4
    INPUT #h, d
NEXT
PRINT
PRINT "long limits:";
FOR n = 1 TO 4
    INPUT #h, l
    PRINT l;
NEXT
PRINT
CLOSE #h

KILL "in1.tmp": KILL "in2.tmp": KILL "in3.tmp": KILL "in4.tmp": KILL "in5.tmp": KILL "in6.tmp"
SYSTEM
bad:
PRINT "  error"; ERR
RESUME NEXT
