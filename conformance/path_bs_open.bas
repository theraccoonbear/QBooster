' Backslash as a path separator in OPEN on Linux and macOS (libqb filepath_fix_directory in gfs_open): every mode and access form, the legacy OPEN "mode",#n,name form, and a name that has a backslash only in its directory part
' requires: posix-paths
$CONSOLE:ONLY
DIM a$, h AS LONG
MKDIR "pbo_dir"
h = FREEFILE
OPEN "pbo_dir\out.txt" FOR OUTPUT AS #h
PRINT #h, "one"
CLOSE #h
PRINT "slash:"; _FILEEXISTS("pbo_dir/out.txt"); "literal:"; _FILEEXISTS("pbo_dir\out.txt")
OPEN "pbo_dir\out.txt" FOR APPEND AS #h
PRINT #h, "two"
CLOSE #h
OPEN "pbo_dir/out.txt" FOR INPUT AS #h
LINE INPUT #h, a$: PRINT "["; a$; "]";
LINE INPUT #h, a$: PRINT "["; a$; "]"
CLOSE #h
OPEN "pbo_dir\out.txt" FOR INPUT AS #h
LINE INPUT #h, a$: PRINT "["; a$; "]"
CLOSE #h
OPEN "pbo_dir\bin.dat" FOR BINARY AS #h
PUT #h, , a$
PRINT LOF(h)
CLOSE #h
PRINT _FILEEXISTS("pbo_dir/bin.dat")
OPEN "pbo_dir\rnd.dat" FOR RANDOM AS #h LEN = 16
PRINT LOF(h)
CLOSE #h
PRINT _FILEEXISTS("pbo_dir/rnd.dat")
OPEN "pbo_dir\acc.dat" FOR OUTPUT ACCESS WRITE AS #h
CLOSE #h
PRINT _FILEEXISTS("pbo_dir/acc.dat")
OPEN "O", #h, "pbo_dir\gw.dat"
CLOSE #h
PRINT _FILEEXISTS("pbo_dir/gw.dat")
OPEN "pbo_dir\\dbl.dat" FOR OUTPUT AS #h
CLOSE #h
PRINT _FILEEXISTS("pbo_dir//dbl.dat"); _FILEEXISTS("pbo_dir/dbl.dat")
KILL "pbo_dir/*.*"
RMDIR "pbo_dir"
PRINT _DIREXISTS("pbo_dir")
SYSTEM
