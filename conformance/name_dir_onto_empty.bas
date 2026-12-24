' NAME of a folder onto an existing empty folder replaces it; onto a non-empty folder, a file or from a file onto a folder it is error 5
$CONSOLE:ONLY
DIM n AS LONG
ON ERROR GOTO handler
MKDIR "ne_a"
MKDIR "ne_b"
OPEN "ne_a/x.txt" FOR OUTPUT AS #1
CLOSE
PRINT "folder onto empty folder"
NAME "ne_a" AS "ne_b"
PRINT _DIREXISTS("ne_a"); _DIREXISTS("ne_b"); _FILEEXISTS("ne_b/x.txt")
PRINT "empty folder onto empty folder"
MKDIR "ne_c"
MKDIR "ne_d"
NAME "ne_c" AS "ne_d"
PRINT _DIREXISTS("ne_c"); _DIREXISTS("ne_d")
PRINT "empty folder onto folder with a file"
MKDIR "ne_e"
NAME "ne_e" AS "ne_b"
PRINT _DIREXISTS("ne_e"); _FILEEXISTS("ne_b/x.txt")
PRINT "folder onto a file"
OPEN "ne_f.txt" FOR OUTPUT AS #1
CLOSE
NAME "ne_e" AS "ne_f.txt"
PRINT _DIREXISTS("ne_e"); _FILEEXISTS("ne_f.txt")
PRINT "file onto a folder"
NAME "ne_f.txt" AS "ne_e"
PRINT _FILEEXISTS("ne_f.txt"); _DIREXISTS("ne_e")
KILL "ne_b/x.txt"
RMDIR "ne_b"
RMDIR "ne_d"
RMDIR "ne_e"
KILL "ne_f.txt"
SYSTEM
handler:
PRINT "error"; ERR; "on line"; _ERRORLINE
RESUME NEXT
