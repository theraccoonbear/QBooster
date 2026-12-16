' expect: conformance/errors/builtin_name_func_inkey.bas:4: error: Name already in use (INKEY)
$CONSOLE:ONLY
SYSTEM
FUNCTION F$ (INKEY$)
    F$ = "a"
END FUNCTION
