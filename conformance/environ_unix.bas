' On a Unix host: _STARTDIR$ and COMMAND$(0) are absolute paths from "/", COMMAND$(0) ends in the executable's name with no suffix, and _OS$ is [LINUX]
' requires: unix-host
$CONSOLE:ONLY
PRINT LEFT$(_STARTDIR$, 1) = "/"
PRINT LEFT$(COMMAND$(0), 1) = "/"; RIGHT$(COMMAND$(0), 13) = "/environ_unix"
PRINT _OS$
SYSTEM
