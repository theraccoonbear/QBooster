' Probes: PRINT and STR$ of an infinite ^ result (DOUBLE, SINGLE and integer operands, zero to a negative power), alone and followed by another item (pending: #31)
$CONSOLE:ONLY
PRINT 1.797693D+308 ^ 4
PRINT 1E+30 ^ 2
PRINT 10 ^ 400
PRINT -(10 ^ 400)
PRINT ("a" = "zz") ^ (-65535&)
PRINT STR$(10 ^ 400)
PRINT 10 ^ 400; 1
SYSTEM
