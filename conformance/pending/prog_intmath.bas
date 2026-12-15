' Program: integer math: factorials in DOUBLE, bit tricks with AND/OR/XOR/NOT, Collatz, digit sums, perfect numbers
' Pending: waits on #3 (FUNCTION, CONST) and #4 (numeric functions)
$CONSOLE:ONLY
DIM i AS INTEGER, n AS LONG, f AS DOUBLE, x AS LONG, c AS INTEGER

PRINT "Factorials in DOUBLE:"
f = 1
FOR i = 1 TO 25
    f = f * i
    IF i <= 5 OR i >= 17 THEN PRINT i; f
NEXT i

PRINT "Bit tricks:"
x = 180
PRINT x; x AND 15; x OR 3; x XOR 255; NOT x
PRINT "popcount:"
FOR i = 0 TO 10
    PRINT i; PopCount%(i);
NEXT i
PRINT
PRINT "power of two?"
FOR i = 1 TO 20
    IF (i AND (i - 1)) = 0 THEN PRINT i;
NEXT i
PRINT
PRINT "lowest set bit of 96:"; 96 AND (-96)
PRINT "swap via xor:";
DIM a AS INTEGER, b AS INTEGER
a = 1234: b = 5678
a = a XOR b: b = a XOR b: a = a XOR b
PRINT a; b
PRINT "flags:"
CONST FLAG_A = 1, FLAG_B = 2, FLAG_C = 4
x = FLAG_A OR FLAG_C
PRINT x; (x AND FLAG_A) <> 0; (x AND FLAG_B) <> 0; (x AND FLAG_C) <> 0
x = x AND NOT FLAG_A
PRINT x
PRINT "shifts by multiply:"; 1 * 2 ^ 10; 1000 \ 2 ^ 3; -17 \ 4; -17 MOD 4; 17 MOD -4

PRINT "Collatz steps:"
FOR n = 1 TO 12
    PRINT n; Collatz%(n);
NEXT n
PRINT
PRINT "longest below 100:";
DIM best AS INTEGER, bestN AS LONG
FOR n = 1 TO 99
    c = Collatz%(n)
    IF c > best THEN best = c: bestN = n
NEXT n
PRINT bestN; best

PRINT "Digit sums:"
PRINT DigitSum&(12345); DigitSum&(99999); DigitSum&(1000000)
PRINT "Perfect numbers below 1000:";
FOR n = 2 TO 999
    x = 1
    FOR i = 2 TO n \ 2
        IF n MOD i = 0 THEN x = x + i
    NEXT i
    IF x = n THEN PRINT n;
NEXT n
PRINT
PRINT "Integer overflow-safe sums:"
DIM big AS LONG
big = 2000000000
PRINT big + 100000000#; big \ 7; big MOD 7
SYSTEM

FUNCTION PopCount% (v AS LONG)
    DIM c AS INTEGER
    DO WHILE v <> 0
        c = c + (v AND 1)
        v = v \ 2
    LOOP
    PopCount% = c
END FUNCTION

FUNCTION Collatz% (n AS LONG)
    DIM steps AS INTEGER, m AS LONG
    m = n
    DO WHILE m <> 1
        IF m MOD 2 = 0 THEN m = m \ 2 ELSE m = 3 * m + 1
        steps = steps + 1
    LOOP
    Collatz% = steps
END FUNCTION

FUNCTION DigitSum& (n AS LONG)
    DIM s AS LONG, m AS LONG
    m = n
    DO WHILE m > 0
        s = s + m MOD 10
        m = m \ 10
    LOOP
    DigitSum& = s
END FUNCTION
