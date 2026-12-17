' NAME old AS new: files and directories, onto an existing file, into another directory, and its errors
$CONSOLE:ONLY
ON ERROR GOTO handler
a$ = "nm_a.txt": b$ = "nm_b.txt"
OPEN a$ FOR OUTPUT AS #1: PRINT #1, "first";: CLOSE #1
NAME a$ AS b$
PRINT _FILEEXISTS(a$); _FILEEXISTS(b$); Content$(b$)
OPEN a$ FOR OUTPUT AS #1: PRINT #1, "second";: CLOSE #1
NAME a$ AS b$
PRINT _FILEEXISTS(a$); Content$(b$)
MKDIR "nm_dir"
NAME b$ AS "nm_dir/" + b$
PRINT _FILEEXISTS(b$); _FILEEXISTS("nm_dir/" + b$)
NAME "nm_dir" AS "nm_dir2"
PRINT _DIREXISTS("nm_dir"); _DIREXISTS("nm_dir2"); _FILEEXISTS("nm_dir2/" + b$)
PRINT "missing"
NAME "nm_nothing.txt" AS "nm_c.txt"
PRINT "empty name"
NAME "" AS "nm_c.txt"
PRINT "into a missing directory"
NAME "nm_dir2/" + b$ AS "nm_none/x.txt"
PRINT "directory into itself"
NAME "nm_dir2" AS "nm_dir2/sub"
PRINT "onto a non-empty directory"
MKDIR "nm_dir3"
NAME "nm_dir3" AS "nm_dir2"
PRINT "file onto a directory"
OPEN a$ FOR OUTPUT AS #1: CLOSE #1
NAME a$ AS "nm_dir3"
PRINT "directory onto a file"
NAME "nm_dir3" AS a$
PRINT "same name"
NAME a$ AS a$
PRINT _FILEEXISTS(a$)
KILL a$
KILL "nm_dir2/" + b$
RMDIR "nm_dir2"
RMDIR "nm_dir3"
PRINT "done"
SYSTEM

handler:
PRINT "error"; ERR; "line"; _ERRORLINE
RESUME NEXT

FUNCTION Content$ (n$)
    OPEN n$ FOR BINARY AS #9
    c$ = SPACE$(LOF(9))
    GET #9, 1, c$
    CLOSE #9
    Content$ = "[" + c$ + "]"
END FUNCTION
