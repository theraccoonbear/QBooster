' legacy OPEN errors: a mode that is empty or not one of R, B, I, O, A (error 54), file number 0 or open twice, a record length of 0 (error 5)
$CONSOLE:ONLY
ON ERROR GOTO bad
PRINT "x": OPEN "X", #1, "ole.txt"
PRINT "empty": OPEN "", #1, "ole.txt"
PRINT "digit": OPEN "1", #1, "ole.txt"
PRINT "space": OPEN " O", #1, "ole.txt"
PRINT "other": OPEN "RW", #1, "ole.txt": PRINT "opened R"
CLOSE #1
KILL "ole.txt"
PRINT "number 0": OPEN "O", #0, "ole.txt"
PRINT "number -1": OPEN "O", #-1, "ole.txt"
PRINT "reclen 0": OPEN "R", #1, "ole.txt", 0
PRINT "reclen -2": OPEN "R", #1, "ole.txt", -2
PRINT "binary reclen 0": OPEN "B", #1, "ole.txt", 0
PRINT "no file yet": PRINT _FILEEXISTS("ole.txt")
OPEN "O", #1, "ole.txt"
PRINT "open twice": OPEN "O", #1, "ole.txt"
PRINT "bad mode first": OPEN "Q", #1, "ole.txt"
CLOSE
KILL "ole.txt"
PRINT "end"
SYSTEM
bad:
PRINT " ->"; ERR
RESUME NEXT
