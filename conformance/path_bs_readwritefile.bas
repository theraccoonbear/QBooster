' Backslash as a path separator in _WRITEFILE and _READFILE$ on Linux and macOS (libqb sub__writefile and func__readfile call filepath_fix_directory): written and read through different spellings, a missing file (error 53), a missing directory (error 76)
' requires: posix-paths
$CONSOLE:ONLY
ON ERROR GOTO handler
MKDIR "pbw_dir"
_WRITEFILE "pbw_dir\f.txt", "through backslash"
PRINT _FILEEXISTS("pbw_dir/f.txt")
PRINT "["; _READFILE$("pbw_dir/f.txt"); "]"
PRINT "["; _READFILE$("pbw_dir\f.txt"); "]"
PRINT "["; _READFILE$("pbw_dir\nothing.txt"); "]"
_WRITEFILE "pbw_dir\nodir\f.txt", "x"
KILL "pbw_dir\f.txt"
RMDIR "pbw_dir"
SYSTEM

handler:
PRINT "error"; ERR; "on line"; _ERRORLINE
RESUME NEXT
