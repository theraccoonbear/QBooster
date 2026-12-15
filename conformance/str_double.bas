' DOUBLE formatting in PRINT and STR$
$CONSOLE:ONLY
DIM d AS DOUBLE
d = 1 / 3: PRINT d; STR$(d)
d = 2 / 3: PRINT d
d = 100 / 3: PRINT d
d = 0.5: PRINT d; STR$(d); "|"
d = -0.5: PRINT d
d = 1D+16: PRINT d
d = 1D+15: PRINT d
d = 1D-16: PRINT d
d = 1D-17: PRINT d
d = 0.1# + 0.2#: PRINT d
d = 123456789012345#: PRINT d
d = 1234567890123456#: PRINT d
d = 12345678901234567#: PRINT d
d = 1D+300: PRINT d
d = 1.5D-300: PRINT d
d = 7.9: PRINT d
d = 1.1#: PRINT d
d = 1.1: PRINT d
d = 2 ^ 0.5: PRINT d
d = 1# / 7: PRINT d; STR$(d)
d = 0.9999999999999999#: PRINT d
d = 9.999999999999999D+15: PRINT d
PRINT 1# / 3; 2.5#; 1D+16; 1D-5
SYSTEM
