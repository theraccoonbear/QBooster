' expect: conformance/errors/fixstr_mid.bas:4: error: MID$ on a STRING * n variable is not supported yet
$CONSOLE:ONLY
DIM a AS STRING * 5
MID$(a, 1, 2) = "xy"
