' _FULLPATH$: the real path of a file or folder, a folder with a trailing slash, "" for "" and error 76 where nothing is; compared through each other so the answer does not depend on where the program runs
' requires: posix-paths
$CONSOLE:ONLY
DIM here AS STRING, d AS STRING
ON ERROR GOTO handler
here = _FULLPATH$(".")
PRINT RIGHT$(here, 1); LEFT$(here, 1); LEN(here) > 1
MKDIR "fp.tmp"
OPEN "fp.tmp/a.txt" FOR OUTPUT AS #1
CLOSE
PRINT _FULLPATH$("fp.tmp") = here + "fp.tmp/"
PRINT _FULLPATH$("fp.tmp/") = here + "fp.tmp/"
PRINT _FULLPATH$("./fp.tmp//") = here + "fp.tmp/"
PRINT _FULLPATH$("fp.tmp/a.txt") = here + "fp.tmp/a.txt"
PRINT _FULLPATH$("fp.tmp/../fp.tmp/./a.txt") = here + "fp.tmp/a.txt"
PRINT _FULLPATH$(here + "fp.tmp//a.txt") = here + "fp.tmp/a.txt"
PRINT _FULLPATH$(here) = here
PRINT _FULLPATH$("fp.tmp/..") = here
PRINT "empty"
d = _FULLPATH$("")
PRINT "["; d; "]"; LEN(d)
PRINT "root"
PRINT _FULLPATH$("/")
PRINT "missing"
d = _FULLPATH$("fp.tmp/nothing.txt")
PRINT "["; d; "]"
d = _FULLPATH$("nodir/x")
PRINT "["; d; "]"
d = _FULLPATH$("fp.tmp/a.txt/")
PRINT "["; d; "]"
KILL "fp.tmp/a.txt"
RMDIR "fp.tmp"
d = _FULLPATH$("fp.tmp")
PRINT "["; d; "]"
SYSTEM
handler:
PRINT "error"; ERR; "on line"; _ERRORLINE
RESUME NEXT
