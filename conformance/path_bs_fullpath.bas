' Backslash as a path separator in _FULLPATH$ on Linux and macOS (libqb func__fullpath calls filepath_fix_directory): files, directories, runs and a trailing backslash, a missing path (error 76)
' requires: posix-paths
$CONSOLE:ONLY
DIM here AS STRING, d AS STRING
ON ERROR GOTO handler
here = _FULLPATH$(".")
MKDIR "pbp_dir"
MKDIR "pbp_dir/sub"
OPEN "pbp_dir/sub/a.txt" FOR OUTPUT AS #1
CLOSE #1
PRINT _FULLPATH$("pbp_dir\sub\a.txt") = here + "pbp_dir/sub/a.txt"
PRINT _FULLPATH$("pbp_dir\sub") = here + "pbp_dir/sub/"
PRINT _FULLPATH$("pbp_dir\sub\") = here + "pbp_dir/sub/"
PRINT _FULLPATH$("pbp_dir\\sub\\\a.txt") = here + "pbp_dir/sub/a.txt"
PRINT _FULLPATH$("pbp_dir\sub\..\sub\.\a.txt") = here + "pbp_dir/sub/a.txt"
PRINT _FULLPATH$("\") = "/"
d = _FULLPATH$("pbp_dir\sub\nothing.txt")
PRINT "["; d; "]"
KILL "pbp_dir\sub\a.txt"
RMDIR "pbp_dir\sub"
RMDIR "pbp_dir"
SYSTEM

handler:
PRINT "error"; ERR; "on line"; _ERRORLINE
RESUME NEXT
