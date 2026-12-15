' AND OR XOR EQV IMP NOT, MOD and \ on negative, float and mixed operands
$CONSOLE:ONLY
DIM a AS INTEGER, b AS INTEGER, x AS LONG, y AS LONG
FOR a = -1 TO 0
    FOR b = -1 TO 0
        PRINT a; b; a AND b; a OR b; a XOR b; a EQV b; a IMP b; NOT a
    NEXT
NEXT
PRINT 12 AND 10; 12 OR 10; 12 XOR 10; 12 EQV 10; 12 IMP 10; NOT 12
x = 65535: y = -65536
PRINT x AND y; x OR y; x XOR y; x EQV y; x IMP y; NOT x
PRINT 5.5 AND 3; 2.5 OR 1; 6.7 XOR 1.2; 1.5 EQV 2.5; 2.5 IMP 3.5; NOT 2.5
PRINT 7 MOD 3; -7 MOD 3; 7 MOD -3; -7 MOD -3; 7.5 MOD 2; 6.5 MOD 2; -7.5 MOD 2
PRINT 7 \ 2; -7 \ 2; 7 \ -2; -7 \ -2; 7.5 \ 2; 6.5 \ 2; -6.5 \ 2; 100000 \ 3
PRINT 1 AND 2 OR 4; NOT 1 AND 3; 1 OR 2 XOR 3; 3 EQV 1 IMP 0
SYSTEM
