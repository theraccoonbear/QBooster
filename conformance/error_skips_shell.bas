' SHELL runs no command when its operand has raised an error (a subscript out of range)
' requires: shell
$CONSOLE:ONLY
DEFLNG A-Z
DIM SHARED e(9) AS LONG, s0(9) AS STRING
ON ERROR GOTO fail
PRINT "SHELL": SHELL "echo x > error_skips_s1" + s0(99): PRINT _FILEEXISTS("error_skips_s1")
PRINT "SHELL _HIDE": SHELL _HIDE "echo x > error_skips_s2" + s0(99): PRINT _FILEEXISTS("error_skips_s2")
PRINT "SHELL()": k = SHELL("echo x > error_skips_s3" + s0(99)): PRINT k; _FILEEXISTS("error_skips_s3")
PRINT "_SHELLHIDE": k = _SHELLHIDE("echo x > error_skips_s4" + s0(99)): PRINT k; _FILEEXISTS("error_skips_s4")
SYSTEM
fail: PRINT "error"; ERR: RESUME NEXT
