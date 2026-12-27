' expect: conformance/errors/define_type_fixstr_long.bas:3: error: _DEFINE AS STRING * 99999999999 is not supported: the length is over 999999999
$CONSOLE:ONLY
_DEFINE S AS STRING * 99999999999
SYSTEM
