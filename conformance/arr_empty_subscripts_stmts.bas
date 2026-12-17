' Probes name() as the target of READ and INPUT #: the first element in memory
$CONSOLE:ONLY
DIM a(1 TO 3) AS LONG, b(2) AS LONG
READ a()
PRINT a(1)
DIM s(1) AS STRING
READ s()
PRINT s(0)
OPEN "arr_empty_subscripts_stmts.tmp" FOR OUTPUT AS #1
PRINT #1, "77,word"
CLOSE #1
OPEN "arr_empty_subscripts_stmts.tmp" FOR INPUT AS #1
INPUT #1, b(), s()
CLOSE #1
KILL "arr_empty_subscripts_stmts.tmp"
PRINT b(0); s(0)
DATA 42,text
SYSTEM
