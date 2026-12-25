' Backslash as a path separator in KILL on Linux and macOS (libqb sub_kill splits the converted name): a file, a wildcard in a directory given with backslashes, a missing file (error 53)
' requires: posix-paths
$CONSOLE:ONLY
ON ERROR GOTO handler
MKDIR "pbk_dir"
MKDIR "pbk_dir/in"
Touch "pbk_dir/a.tmp"
Touch "pbk_dir/b.tmp"
Touch "pbk_dir/keep.txt"
Touch "pbk_dir/in/c.tmp"
KILL "pbk_dir\a.tmp"
PRINT _FILEEXISTS("pbk_dir/a.tmp"); _FILEEXISTS("pbk_dir/b.tmp")
KILL "pbk_dir\*.tmp"
PRINT _FILEEXISTS("pbk_dir/b.tmp"); _FILEEXISTS("pbk_dir/keep.txt"); _FILEEXISTS("pbk_dir/in/c.tmp")
KILL "pbk_dir\in\c.tmp"
PRINT _FILEEXISTS("pbk_dir/in/c.tmp")
PRINT "missing"
KILL "pbk_dir\in\c.tmp"
KILL "pbk_dir\nodir\x.tmp"
KILL "pbk_dir\keep.txt"
RMDIR "pbk_dir\in"
RMDIR "pbk_dir"
PRINT _DIREXISTS("pbk_dir")
SYSTEM

SUB Touch (f$)
    OPEN f$ FOR OUTPUT AS #1
    CLOSE #1
END SUB

handler:
PRINT "error"; ERR; "on line"; _ERRORLINE
RESUME NEXT
