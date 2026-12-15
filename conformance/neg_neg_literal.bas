' Probes: unary minus applied to a parenthesised negative literal (SINGLE, DOUBLE, INTEGER, LONG), in PRINT, inside an expression and in stores
$CONSOLE:ONLY
DIM r AS INTEGER, d AS DOUBLE
PRINT -(-1.5)
PRINT -(-7.!)
PRINT -(-9532066039.89)
PRINT -(-2)
PRINT -(-32768)
PRINT -(-2147483648)
PRINT 3 - (-(-2.5))
d = -(-19.601374D-29): PRINT d
r = -(-2.5): PRINT r
SYSTEM
