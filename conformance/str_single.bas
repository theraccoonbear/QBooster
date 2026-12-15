' SINGLE formatting in PRINT and STR$
$CONSOLE:ONLY
DIM a AS SINGLE
a = 1 / 3: PRINT a; STR$(a)
a = 2 / 3: PRINT a; STR$(a)
a = 100 / 3: PRINT a
a = 0.5: PRINT a; STR$(a); "|"
a = -0.5: PRINT a; STR$(a); "|"
a = 1E+7: PRINT a; STR$(a)
a = 1E+6: PRINT a
a = 9999999: PRINT a
a = 12345678: PRINT a
a = 1234567: PRINT a
a = 1E-5: PRINT a
a = 1.5E-5: PRINT a
a = 1E-7: PRINT a
a = 1.234567E-8: PRINT a
a = 1E+38: PRINT a
a = 1E-38: PRINT a
a = 3.402823E+38: PRINT a
a = 123.456: PRINT a
a = -123.456: PRINT a
a = 0.1: PRINT a
a = 1.1 * 3: PRINT a
a = 100: PRINT a; STR$(a)
a = -0: PRINT a
PRINT 0.1 + 0.2; 999999.9; 1E+15; 1.5; 2.5E+10; -1E-10
SYSTEM
