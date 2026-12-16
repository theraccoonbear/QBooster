' RMDIR errors: missing directory, empty name, non-empty directory (75), a file, ".", a missing parent, a second RMDIR of the same directory; the statement after a handled error
$CONSOLE:ONLY
ON ERROR GOTO bad
PRINT "missing": RMDIR "rme_missing"
PRINT "empty name": RMDIR ""
PRINT "missing parent": RMDIR "rme_nodir/sub"
MKDIR "rme_full"
OPEN "rme_full/f.txt" FOR OUTPUT AS #1
PRINT #1, "x"
CLOSE #1
PRINT "non-empty file": RMDIR "rme_full"
PRINT _DIREXISTS("rme_full"); _FILEEXISTS("rme_full/f.txt")
KILL "rme_full/f.txt"
MKDIR "rme_full/sub"
PRINT "non-empty dir": RMDIR "rme_full"
RMDIR "rme_full/sub"
RMDIR "rme_full"
PRINT _DIREXISTS("rme_full")
PRINT "removed twice": RMDIR "rme_full"
OPEN "rme_file.txt" FOR OUTPUT AS #1
CLOSE #1
PRINT "a file": RMDIR "rme_file.txt"
PRINT _FILEEXISTS("rme_file.txt")
KILL "rme_file.txt"
PRINT "dot": RMDIR "."
PRINT "end"
SYSTEM
bad:
PRINT " ->"; ERR; _ERRORMESSAGE$
RESUME NEXT
