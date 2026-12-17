' _CWD$ is the current directory with a trailing /: the executable's directory at startup, then wherever CHDIR moves it; CHDIR errors (the root directory: cwd_root)
$CONSOLE:ONLY
DIM c AS STRING, d AS STRING, f AS INTEGER
ON ERROR GOTO handler

c = _CWD$
PRINT RIGHT$(c, 1) = "/"; RIGHT$(c, 2) = "//"
f = FREEFILE
OPEN "cwd_mark.tmp" FOR OUTPUT AS #f
CLOSE #f
PRINT _FILEEXISTS(c + "cwd_mark.tmp")
KILL "cwd_mark.tmp"

MKDIR "cwd_sub.tmp"
CHDIR "cwd_sub.tmp"
d = _CWD$
PRINT d = c + "cwd_sub.tmp/"
CHDIR ".."
PRINT _CWD$ = c
CHDIR c + "cwd_sub.tmp/"
PRINT _CWD$ = d
CHDIR "./"
PRINT _CWD$ = d
CHDIR c
RMDIR "cwd_sub.tmp"

CHDIR "cwd_missing.tmp"
PRINT _CWD$ = c
CHDIR ""
PRINT _CWD$ = c
CHDIR c + "cwd_missing.tmp/x"
PRINT _CWD$ = c
f = FREEFILE
CHDIR c
OPEN "cwd_file.tmp" FOR OUTPUT AS #f
CLOSE #f
CHDIR "cwd_file.tmp"
PRINT _CWD$ = c
KILL "cwd_file.tmp"
PRINT LEN(_CWD$) = LEN(c)
SYSTEM

handler:
PRINT "error"; ERR
RESUME NEXT
