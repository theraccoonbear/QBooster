' Program: number formatting table: PRINT with ; and , separators, STR$, LTRIM$, negatives, SINGLE and DOUBLE edge values
' Pending: waits on #4 (string library: LTRIM$, STR$, SQR, CINT)
$CONSOLE:ONLY
DIM i AS INTEGER
DIM s AS SINGLE, d AS DOUBLE
DIM l AS LONG

PRINT "Integers:"
FOR i = -2 TO 2
    PRINT i; STR$(i); "["; LTRIM$(STR$(i)); "]"
NEXT i
PRINT 32767; -32768; 100000; -100000

PRINT "Separators:"
PRINT 1; 2; 3
PRINT 1, 2, 3
PRINT "a", "b"; "c", 4
PRINT "x"; : PRINT "y"
PRINT 1; "-"; 2; "-"; -3

PRINT "Powers of ten, SINGLE:"
s = 1
FOR i = 0 TO 10
    PRINT s;
    s = s * 10
NEXT i
PRINT
s = 1
FOR i = 1 TO 10
    s = s / 10
    PRINT s;
NEXT i
PRINT

PRINT "Powers of ten, DOUBLE:"
d = 1
FOR i = 0 TO 18 STEP 3
    PRINT d;
    d = d * 1000
NEXT i
PRINT
d = 1
FOR i = 1 TO 12 STEP 3
    d = d / 1000
    PRINT d;
NEXT i
PRINT

PRINT "Fractions:"
PRINT 1 / 3; 2 / 3; 1 / 7
PRINT 1! / 3; 2! / 3; 1! / 7
PRINT 0.1 + 0.2; 0.1! + 0.2!
PRINT 3.14159265358979; 3.14159265358979#; 2.5; -2.5; 100.5
PRINT 123456789; 1234567890123#; 12345678.9; 123456.789
PRINT .5; -.5; 5E-5; 1.5E10; 1D+15; 1D+16

PRINT "Rounding:"
FOR i = 0 TO 6
    PRINT i + 0.5; CINT(i + 0.5); INT(i + 0.5); FIX(-i - 0.5);
NEXT i
PRINT

PRINT "Edge values:"
l = 2147483647
PRINT l; -l - 1
s = 16777216
PRINT s; s + 1; 9999999; 99999999; 0.9999999
d = 9007199254740992#
PRINT d; d + 1; 0.1 * 3; 1 / 0.3
PRINT STR$(1E10); STR$(1D-10); STR$(-1E-5)
PRINT LEN(STR$(12345)); LEN(STR$(-12345)); LEN(STR$(0))
PRINT "Table:"
PRINT "n", "n^2", "sqrt", "1/n"
FOR i = 1 TO 8
    PRINT i, i * i, SQR(i), 1 / i
NEXT i
SYSTEM
