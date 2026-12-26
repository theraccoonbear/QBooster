' SHELL _DONTWAIT with an empty command does nothing; with _HIDE (either order) and no or an empty command it is error 5
' requires: shell
$CONSOLE:ONLY
ON ERROR GOTO h
PRINT "a"
SHELL _DONTWAIT ""
PRINT "b"
SHELL _HIDE _DONTWAIT ""
PRINT "c"
SHELL _DONTWAIT _HIDE ""
PRINT "d"
SHELL _HIDE _DONTWAIT
PRINT "e"
SHELL _DONTWAIT _HIDE
PRINT "f"
SYSTEM
h:
PRINT "error"; ERR; "line"; _ERRORLINE
RESUME NEXT
