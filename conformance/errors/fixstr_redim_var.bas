' expect: conformance/errors/fixstr_redim_var.bas:4: error: array 'A' was declared AS STRING
$CONSOLE:ONLY
REDIM a(2) AS STRING
REDIM a(3) AS STRING * 5
SYSTEM
