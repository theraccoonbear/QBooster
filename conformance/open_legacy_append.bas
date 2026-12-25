' legacy OPEN "A", #n, file$: appends to an existing file, creates a missing one
$CONSOLE:ONLY
OPEN "A", #1, "ola.txt"
PRINT #1, "new"
PRINT LOF(1)
CLOSE #1
OPEN "A", #1, "ola.txt"
PRINT #1, "more"
CLOSE #1
OPEN "ola.txt" FOR INPUT AS #1
DO UNTIL EOF(1)
    LINE INPUT #1, a$
    PRINT "["; a$; "]"
LOOP
CLOSE #1
KILL "ola.txt"
SYSTEM
