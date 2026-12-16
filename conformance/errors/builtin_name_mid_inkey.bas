' expect: conformance/errors/builtin_name_mid_inkey.bas:3: error: MID$ expects a string variable/array-element as its first argument
$CONSOLE:ONLY
MID$(INKEY$, 1) = "a"
SYSTEM
