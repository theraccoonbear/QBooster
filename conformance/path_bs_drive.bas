' A DOS drive path on Linux and macOS: backslashes become slashes, so "C:\x\y" is the relative path "C:/x/y" and nothing is found (libqb filepath_fix_directory); the errors OPEN, MKDIR, KILL and _FILEEXISTS give for it
' requires: posix-paths plain-colons
$CONSOLE:ONLY
ON ERROR GOTO handler
PRINT _FILEEXISTS("C:\x"); _DIREXISTS("C:\x"); _DIREXISTS("C:\")
OPEN "C:\x\y.txt" FOR INPUT AS #1
OPEN "C:\x\y.txt" FOR OUTPUT AS #1
MKDIR "C:\x"
KILL "C:\x\y.txt"
RMDIR "C:\x"
CHDIR "C:\x"
NAME "C:\x" AS "C:\y"
MKDIR "pbx_C:"
MKDIR "pbx_C:\x"
PRINT _DIREXISTS("pbx_C:/x"); _DIREXISTS("pbx_C:\x")
OPEN "pbx_C:\x\y.txt" FOR OUTPUT AS #1
PRINT #1, "drive"
CLOSE #1
PRINT _FILEEXISTS("pbx_C:/x/y.txt")
KILL "pbx_C:\x\y.txt"
RMDIR "pbx_C:\x"
RMDIR "pbx_C:"
PRINT _DIREXISTS("pbx_C:")
SYSTEM

handler:
PRINT "error"; ERR; "on line"; _ERRORLINE
RESUME NEXT
