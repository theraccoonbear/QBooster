' expect: conformance/errors/fixstr_param_lib_const.bas:5: error: Cannot convert type (STRING * N) to symbol
$CONSOLE:ONLY
CONST N = 4
DECLARE LIBRARY
SUB S (a AS STRING * N)
END DECLARE
