' Program: recursive FUNCTIONs and SUBs: Fibonacci, Towers of Hanoi, GCD, factorial, power, binary digits
' Pending: waits on #3 (SUB/FUNCTION, DIM SHARED)
$CONSOLE:ONLY
DIM moves AS LONG, i AS INTEGER
DIM SHARED hanoiCount AS LONG, hanoiVerbose AS INTEGER

PRINT "Fibonacci:"
FOR i = 0 TO 20
    PRINT Fib&(i);
NEXT i
PRINT

PRINT "Towers of Hanoi, 3 disks:"
hanoiVerbose = -1
Hanoi 3, "A", "C", "B"
hanoiVerbose = 0
PRINT "moves ="; hanoiCount
hanoiCount = 0
Hanoi 10, "A", "C", "B"
PRINT "moves for 10 disks ="; hanoiCount

PRINT "GCD / LCM:"
PRINT Gcd&(48, 18); Gcd&(17, 5); Gcd&(1071, 462); Gcd&(0, 9)
PRINT 48 * 18 \ Gcd&(48, 18)

PRINT "Factorials:"
FOR i = 0 TO 12
    PRINT i; "! ="; Fact&(i)
NEXT i

PRINT "Powers:"
PRINT Power#(2, 10); Power#(3, 5); Power#(2, -2); Power#(10, 0)

PRINT "Binary:"
FOR i = 0 TO 20 STEP 5
    PRINT i; "="; Bin$(i)
NEXT i
PRINT Bin$(255)
PRINT "Ackermann(2,3) ="; Ack&(2, 3)
SYSTEM

FUNCTION Fib& (n AS INTEGER)
    IF n < 2 THEN
        Fib& = n
    ELSE
        Fib& = Fib&(n - 1) + Fib&(n - 2)
    END IF
END FUNCTION

SUB Hanoi (n AS INTEGER, src AS STRING, dst AS STRING, tmp AS STRING)
    IF n = 0 THEN EXIT SUB
    Hanoi n - 1, src, tmp, dst
    hanoiCount = hanoiCount + 1
    IF hanoiVerbose THEN PRINT "move disk"; n; "from "; src; " to "; dst
    Hanoi n - 1, tmp, dst, src
END SUB

FUNCTION Gcd& (a AS LONG, b AS LONG)
    IF b = 0 THEN Gcd& = a ELSE Gcd& = Gcd&(b, a MOD b)
END FUNCTION

FUNCTION Fact& (n AS INTEGER)
    IF n <= 1 THEN Fact& = 1 ELSE Fact& = n * Fact&(n - 1)
END FUNCTION

FUNCTION Power# (b AS DOUBLE, e AS INTEGER)
    IF e = 0 THEN
        Power# = 1
    ELSEIF e < 0 THEN
        Power# = 1 / Power#(b, -e)
    ELSE
        Power# = b * Power#(b, e - 1)
    END IF
END FUNCTION

FUNCTION Bin$ (n AS LONG)
    IF n < 2 THEN
        Bin$ = LTRIM$(STR$(n))
    ELSE
        Bin$ = Bin$(n \ 2) + LTRIM$(STR$(n MOD 2))
    END IF
END FUNCTION

FUNCTION Ack& (m AS LONG, n AS LONG)
    IF m = 0 THEN
        Ack& = n + 1
    ELSEIF n = 0 THEN
        Ack& = Ack&(m - 1, 1)
    ELSE
        Ack& = Ack&(m - 1, Ack&(m, n - 1))
    END IF
END FUNCTION
