' _STARTDIR$ format, COMMAND$ and COMMAND$(0), ENVIRON$ and the ENVIRON statement, _OS$, TIMER and TIMER(0.001)
$CONSOLE:ONLY
DIM sd AS STRING, t AS SINGLE, t2 AS DOUBLE, d AS DOUBLE, d2 AS DOUBLE
sd = _STARTDIR$
PRINT LEFT$(sd, 1) = "/"; RIGHT$(sd, 1) = "/"; LEN(sd) > 1; INSTR(sd, "\")
PRINT (RIGHT$(sd, 4) = "/env") OR (RIGHT$(sd, 8) = "/environ")
PRINT "["; COMMAND$; "]"; LEN(COMMAND$(0)) > 0; LEFT$(COMMAND$(0), 1) = "/"; RIGHT$(COMMAND$(0), 7) = "environ"; "["; COMMAND$(1); "]"
ENVIRON "QBTEST_VAR=hello world"
PRINT "["; ENVIRON$("QBTEST_VAR"); "]["; ENVIRON$("QBTEST_UNSET_VAR"); "]"
ENVIRON "QBTEST_VAR=second"
PRINT "["; ENVIRON$("QBTEST_VAR"); "]"
ENVIRON "QBTEST_VAR="
PRINT "["; ENVIRON$("QBTEST_VAR"); "]"
PRINT _OS$
t = TIMER
PRINT t >= 0; t < 86400.5
t2 = TIMER(0.001)
PRINT t2 >= 0; t2 < 86400.5; t2 * 1000 = INT(t2 * 1000 + 0.5) OR ABS(t2 * 1000 - INT(t2 * 1000 + 0.5)) < 0.001
d = ABS(TIMER - t): IF d > 43200 THEN d = 86400 - d
d2 = ABS(TIMER(0.001) - t2): IF d2 > 43200 THEN d2 = 86400 - d2
PRINT d < 1; d2 < 1
SYSTEM
