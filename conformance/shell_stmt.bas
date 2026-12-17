' SHELL and SHELL _HIDE statements, SHELL() and _SHELLHIDE() functions on Linux: the command's output among the program's, exit statuses, empty commands and their errors
' requires: shell
$CONSOLE:ONLY
ON ERROR GOTO h
PRINT "before"
SHELL "echo one"
PRINT "after"
PRINT "pending";
SHELL "echo two"
PRINT "next"
c$ = "echo three; echo four"
SHELL c$
SHELL ""
SHELL
PRINT "-- _HIDE"
SHELL _HIDE "echo hidden"
SHELL _HIDE ""
SHELL _HIDE
PRINT "-- SHELL()"
PRINT SHELL("exit 3")
PRINT SHELL("exit 300")
PRINT SHELL("true")
PRINT SHELL("")
PRINT SHELL("no_such_cmd_396 2>/dev/null")
PRINT SHELL("echo out")
r&& = SHELL("exit 7")
PRINT r&&
PRINT LEN(STR$(SHELL("exit 1")))
PRINT "-- _SHELLHIDE()"
PRINT _SHELLHIDE("exit 4")
PRINT _SHELLHIDE("true")
PRINT _SHELLHIDE("echo shown")
PRINT _SHELLHIDE("")
PRINT "-- files"
SHELL "echo made > shell_396.txt"
OPEN "shell_396.txt" FOR INPUT AS #1
LINE INPUT #1, l$
CLOSE #1
PRINT l$
SHELL _HIDE "rm shell_396.txt"
PRINT _FILEEXISTS("shell_396.txt")
PRINT "-- stdin"
PRINT SHELL("read x")
PRINT "done"
SYSTEM

h:
PRINT "error"; ERR; "line"; _ERRORLINE
RESUME NEXT
