' Integer arithmetic: precedence, \, MOD, ^, overflow
$CONSOLE:ONLY
DIM i AS INTEGER, l AS LONG
PRINT 2 + 3 * 4; (2 + 3) * 4; 10 - 2 - 3; 100 / 10 / 2
PRINT 2 ^ 3 ^ 2; -2 ^ 2; 2 ^ -1; (-2) ^ 2; 2 ^ 10
PRINT 7 \ 2; -7 \ 2; 7 \ -2; -7 \ -2
PRINT 7 MOD 3; -7 MOD 3; 7 MOD -3; -7 MOD -3
PRINT 10 \ 3 * 2; 10 MOD 4 + 1; 2 * 3 MOD 4; 17 MOD 5 \ 2
PRINT 3 * -2; -3 * -2; 5 - -5
i = 7: l = 100000
PRINT -i \ 2; i MOD 3; i / 2; i * i; -i ^ 2
PRINT l * l; l * 2; i + l
i = 300: PRINT i * i; i * 200
l = 2147483647: PRINT l + 1
i = 32767: i = i + 1: PRINT i
SYSTEM
