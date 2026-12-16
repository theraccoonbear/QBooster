' expect: conformance/errors/fixstr_redim.bas:4: error: array 'A' was declared AS STRING * 4
$CONSOLE:ONLY
REDIM a(2) AS STRING * 4
REDIM a(3) AS STRING * 5
SYSTEM
