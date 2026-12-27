' Backslash as a path separator in NAME ... AS on Linux and macOS (libqb sub_name converts both names): a file moved between directories, a directory renamed, a missing source (error 53)
' requires: posix-paths
$CONSOLE:ONLY
ON ERROR GOTO handler
MKDIR "pbn_a"
MKDIR "pbn_b"
OPEN "pbn_a/f.txt" FOR OUTPUT AS #1
PRINT #1, "moved"
CLOSE #1
NAME "pbn_a\f.txt" AS "pbn_b\g.txt"
PRINT _FILEEXISTS("pbn_a/f.txt"); _FILEEXISTS("pbn_b/g.txt")
NAME "pbn_b\g.txt" AS "pbn_a\h.txt"
PRINT _FILEEXISTS("pbn_b/g.txt"); _FILEEXISTS("pbn_a/h.txt")
NAME "pbn_a" AS "pbn_c"
PRINT _DIREXISTS("pbn_a"); _DIREXISTS("pbn_c"); _FILEEXISTS("pbn_c/h.txt")
NAME "pbn_c\nothing.txt" AS "pbn_b\x.txt"
NAME "pbn_c\h.txt" AS "pbn_nodir\x.txt"
OPEN "pbn_c\h.txt" FOR INPUT AS #1
LINE INPUT #1, a$
CLOSE #1
PRINT a$
KILL "pbn_c\h.txt"
RMDIR "pbn_c"
RMDIR "pbn_b"
SYSTEM

handler:
PRINT "error"; ERR; "on line"; _ERRORLINE
RESUME NEXT
