' Exponent literals: F (_FLOAT) beside E and D, upper and lower case, with and without a sign or digits; in PRINT, expressions, stores to each numeric type, CONSTs with and without a suffix, SUB arguments and comparisons
$CONSOLE:ONLY
PRINT 1.5F3; 2F10; 1F-3; .5F1; 1F+0; 3F; 1f2; 2.5f-1
PRINT 23E+; 23E-; 23E; 4D; 4D+; 5.5d; 1e1; 1d1
PRINT 1F1 / 3; 1D1 / 3; 1E1 / 3; 1F0 / 3 * 3
PRINT 1.234567890123456789F0; 0.1F0 + 0.2F0; 1F0 / 10
PRINT -1.5F3; -2F-2; 3 - 1F0; 2 * -1F1
PRINT 1F300 * 1F5; 1F-300 * 1F10
PRINT 12345678901234567890F0; 1F19; 1F18
a## = 1.5F3: b# = 1.1F0: c! = 1F1: d& = 2.5F0: e% = 3.5F0: f%% = 1F2: g~& = 4F9: h&& = 9F18: i~%% = 2F2
PRINT a##; b#; c!; d&; e%; f%%; g~&; h&&; i~%%
CONST k1## = 32F+0, k2## = 32F+2, k3## = 32F-30
CONST k4 = 1.5F3, k5 = 2F10, k6 = 1F-5, k7# = 1.25F1, k8! = 1F1, k9& = 1.5F0
PRINT k1##; k2##; k3##; k4; k5; k6; k7#; k8!; k9&
PRINT k4 / 7; k6 * 3; k3## * 2
CONST k10 = 1618033F-6
PRINT k10; k10 * 2
IF 1F1 = 10 THEN PRINT "eq"
IF 1.5F0 > 1.4F0 AND 2F0 <> 3F0 THEN PRINT "cmp"
show 2.5F2
PRINT STR$(1F1); STR$(1.5F-1); LEN(STR$(2F2))
PRINT INT(2.7F0); FIX(-2.7F0); ABS(-3F0); SQR(4F0); CINT(2.5F0); CLNG(3.5F0)
x = 7F-1: PRINT x
SYSTEM

SUB show (v AS DOUBLE)
    PRINT v
END SUB
