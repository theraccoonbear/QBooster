' _STARTDIR$ and COMMAND$(0) are absolute paths from "/", and COMMAND$(0) ends in the executable's name with no suffix
' requires: posix-paths
$CONSOLE:ONLY
PRINT LEFT$(_STARTDIR$, 1) = "/"
PRINT LEFT$(COMMAND$(0), 1) = "/"; RIGHT$(COMMAND$(0), 14) = "/environ_posix"
SYSTEM
