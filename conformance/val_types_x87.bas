' VAL with an integer type argument and a float input outside the type's range: the result is the host's long double to integer conversion (the rest is in val_types)
' requires: x87-long-double
$CONSOLE:ONLY
PRINT VAL("1E19", _INTEGER64); VAL("-1E19", _INTEGER64); VAL("1E30", LONG); VAL("9.3E18", _INTEGER64)
PRINT VAL("-1.5", _UNSIGNED LONG); VAL("-1E3", _UNSIGNED _INTEGER64); VAL("1E20", _UNSIGNED _INTEGER64); VAL("1E30", _UNSIGNED _BYTE)
SYSTEM
