' legacy OPEN "O", #n, file$: creates or truncates the file, sequential output
$CONSOLE:ONLY
OPEN "O", #1, "olo.txt"
PRINT #1, "first"
PRINT #1, "second"; 2
CLOSE #1
OPEN "olo.txt" FOR INPUT AS #1
DO UNTIL EOF(1)
    LINE INPUT #1, a$
    PRINT "["; a$; "]"
LOOP
CLOSE #1
OPEN "O", #1, "olo.txt"
PRINT #1, "again"
PRINT LOF(1)
CLOSE #1
OPEN "olo.txt" FOR INPUT AS #1
LINE INPUT #1, a$
PRINT "["; a$; "]"; EOF(1)
CLOSE #1
KILL "olo.txt"
SYSTEM
