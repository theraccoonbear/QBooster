' Comparisons and logical operators
$CONSOLE:ONLY
DIM s AS SINGLE, d AS DOUBLE
PRINT 5 > 3; 5 = 3; 5 < 3; 5 <> 3; 5 >= 5; 5 <= 4
PRINT NOT 5; NOT 0; NOT -1; NOT 2.5
PRINT 5 AND 3; 5 OR 2; 5 XOR 1; 5 EQV 3; 5 IMP 3; 5.5 AND 3
PRINT 1 + 2 = 3; NOT 1 = 2; 3 > 2 AND 2 > 1; 1 OR 2 AND 4
s = 2.1
IF s = 2.1 THEN PRINT "single eq literal" ELSE PRINT "single ne literal"
d = 2.1
IF d = 2.1 THEN PRINT "double eq literal" ELSE PRINT "double ne literal"
IF s = d THEN PRINT "s eq d" ELSE PRINT "s ne d"
IF d = 2.1# THEN PRINT "double eq double literal" ELSE PRINT "double ne double literal"
SYSTEM
