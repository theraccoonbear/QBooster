' expect: conformance/errors/builtin_name_mid_chr.bas:3: error: Incorrect number of arguments - Reference: CHR$(code%)
$CONSOLE:ONLY
MID$(CHR$, 1) = "a"
SYSTEM
