' _STR_NAT_EOL is the native line ending of the target: LF where paths are POSIX
' requires: posix-paths
$CONSOLE:ONLY
CONST eol$ = _STR_NAT_EOL
PRINT LEN(_STR_NAT_EOL); ASC(_STR_NAT_EOL); _STR_NAT_EOL = _STR_LF; LEN(eol$)
PRINT "a" + _STR_NAT_EOL + "b"
SYSTEM
