' expect: conformance/errors/def_fn_string.bas:3: error: Command not implemented
$CONSOLE:ONLY
DEF FNs$ (a$) = a$ + "!"
PRINT FNs$("x")
SYSTEM
