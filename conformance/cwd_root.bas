' _CWD$ is an absolute path from the root directory "/"; CHDIR "/" and CHDIR errors from there
' requires: posix-paths
$CONSOLE:ONLY
DIM c AS STRING
ON ERROR GOTO handler

c = _CWD$
PRINT LEFT$(c, 1) = "/"
CHDIR "/"
PRINT _CWD$
CHDIR "cwd_missing.tmp"
PRINT _CWD$
CHDIR ""
PRINT _CWD$
CHDIR c + "cwd_missing.tmp/x"
PRINT _CWD$
SYSTEM

handler:
PRINT "error"; ERR
RESUME NEXT
