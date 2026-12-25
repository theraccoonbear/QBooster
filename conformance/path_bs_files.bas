' Backslash as a path separator in _FILES$ on Linux and macOS (libqb func__files converts the file spec; the FILES statement converts it the same way but prints the absolute path and the free space of the host, so it has no case): a wildcard in a directory, a nested directory with a wildcard, one name, a missing directory
' requires: posix-paths
$CONSOLE:ONLY
DIM e AS STRING
MKDIR "pbf_dir"
MKDIR "pbf_dir/sub"
Touch "pbf_dir/a.txt"
Touch "pbf_dir/b.txt"
Touch "pbf_dir/c.dat"
Touch "pbf_dir/sub/z.txt"
e = _FILES$("pbf_dir\*.txt")
DO WHILE LEN(e)
    PRINT "["; e; "]";
    e = _FILES$
LOOP
PRINT
e = _FILES$("pbf_dir\sub\*.txt")
DO WHILE LEN(e)
    PRINT "["; e; "]";
    e = _FILES$
LOOP
PRINT
e = _FILES$("pbf_dir\nodir\*.txt")
PRINT "["; e; "]"
e = _FILES$("pbf_dir\c.dat")
PRINT "["; e; "]["; _FILES$; "]"
KILL "pbf_dir\*.*"
KILL "pbf_dir\sub\z.txt"
RMDIR "pbf_dir\sub"
RMDIR "pbf_dir"
SYSTEM

SUB Touch (f$)
    OPEN f$ FOR OUTPUT AS #1
    CLOSE #1
END SUB
