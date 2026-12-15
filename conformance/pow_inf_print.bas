' Probes: PRINT and STR$ of infinite results of ^ and arithmetic on them (no printed sign of a NaN: it differs between x86 and arm) (DOUBLE, SINGLE, integer operands), alone, with separators and followed by another item
$CONSOLE:ONLY
DIM d AS DOUBLE, s AS SINGLE
PRINT 1.797693D+308 ^ 4
PRINT 1E+30 ^ 2
PRINT 10 ^ 400
PRINT -(10 ^ 400)
PRINT ("a" = "zz") ^ (-65535&)
PRINT STR$(10 ^ 400)
PRINT 10 ^ 400; 1
PRINT 10 ^ 400, 1
PRINT 1; 10 ^ 400
PRINT 10 ^ 400; 10 ^ 400
PRINT -(10 ^ 400); 2
PRINT 10 ^ 400; "x"
PRINT 10 ^ 400 - 10 ^ 400
PRINT (10 ^ 400) * 0
PRINT 10 ^ 400 + 1
PRINT 0 ^ -1
PRINT 10 ^ 400; 10 ^ 400 - 10 ^ 400
d = 10 ^ 400: PRINT d; STR$(d)
s = 10 ^ 400: PRINT s; STR$(s)
d = -(10 ^ 400): PRINT d; 3
s = d: PRINT s; 3
PRINT 1.5D+300 ^ 2; 5
PRINT 2 ^ 1024; 6
PRINT 2 ^ 128!; 7
SYSTEM
