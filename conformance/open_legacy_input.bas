' legacy OPEN "I", #n, file$: sequential input of an existing file; a missing file is error 53 and does not create it
$CONSOLE:ONLY
ON ERROR GOTO bad
OPEN "oli.txt" FOR OUTPUT AS #1
PRINT #1, "line one"
PRINT #1, "line two"
CLOSE #1
OPEN "I", #1, "oli.txt"
DO UNTIL EOF(1)
    LINE INPUT #1, a$
    PRINT "["; a$; "]"
LOOP
PRINT LOF(1)
CLOSE #1
PRINT "missing"
OPEN "I", #1, "oli_missing.txt"
PRINT _FILEEXISTS("oli_missing.txt")
KILL "oli.txt"
SYSTEM
bad:
PRINT " ->"; ERR
RESUME NEXT
