' Backslash as a path separator in _FILEEXISTS and _DIREXISTS on Linux and macOS (libqb func__fileexists and func__direxists call filepath_fix_directory): files, directories, a trailing backslash, runs of backslashes, a leading backslash
' requires: posix-paths
$CONSOLE:ONLY
MKDIR "pbe_dir"
MKDIR "pbe_dir/sub"
OPEN "pbe_dir/sub/f.txt" FOR OUTPUT AS #1
CLOSE #1
PRINT _FILEEXISTS("pbe_dir\sub\f.txt"); _FILEEXISTS("pbe_dir/sub\f.txt"); _FILEEXISTS("pbe_dir\sub/f.txt")
PRINT _FILEEXISTS("pbe_dir\sub\g.txt"); _FILEEXISTS("pbe_dir\sub"); _FILEEXISTS("pbe_dir\nothing\f.txt")
PRINT _DIREXISTS("pbe_dir\sub"); _DIREXISTS("pbe_dir\sub\"); _DIREXISTS("pbe_dir\sub\\"); _DIREXISTS("pbe_dir\"); _DIREXISTS("pbe_dir")
PRINT _DIREXISTS("pbe_dir\\sub"); _DIREXISTS("pbe_dir\\\sub"); _DIREXISTS(".\pbe_dir"); _DIREXISTS("pbe_dir\.\sub"); _DIREXISTS("pbe_dir\sub\..")
PRINT _DIREXISTS("pbe_dir\sub\f.txt"); _DIREXISTS("pbe_dir\none"); _DIREXISTS("")
PRINT _DIREXISTS("\"); _DIREXISTS("\\"); _FILEEXISTS("\"); _FILEEXISTS("")
KILL "pbe_dir\sub\f.txt"
RMDIR "pbe_dir\sub"
RMDIR "pbe_dir"
PRINT _DIREXISTS("pbe_dir")
SYSTEM
