' expect: conformance/errors/def_fn_block.bas:3: error: Command not implemented
$CONSOLE:ONLY
DEF FNtwice (x)
    IF x < 0 THEN EXIT DEF
    FNtwice = x * 2
END DEF
PRINT FNtwice(3)
SYSTEM
