' Diagnostic (not a conformance case): what qb64pe and qbooster report on Windows for paths, _OS$, $IF, and line endings
$CONSOLE:ONLY
DIM f AS INTEGER, s AS STRING, i AS INTEGER
PRINT "os "; _OS$
$IF WIN THEN
    PRINT "if WIN"
$ELSE
    PRINT "if not WIN"
$END IF
$IF LINUX THEN
    PRINT "if LINUX"
$END IF
PRINT "cwd "; _CWD$
PRINT "startdir "; _STARTDIR$
PRINT "command0 "; COMMAND$(0)
f = FREEFILE
OPEN "probe_out.tmp" FOR OUTPUT AS #f
PRINT #f, "ab"
PRINT #f, 1; 2
WRITE #f, "c", 3
CLOSE #f
f = FREEFILE
OPEN "probe_out.tmp" FOR BINARY AS #f
s = SPACE$(LOF(f))
GET #f, 1, s
CLOSE #f
PRINT "file bytes";
FOR i = 1 TO LEN(s)
    PRINT ASC(s, i);
NEXT
PRINT
KILL "probe_out.tmp"
SYSTEM
