' expect: conformance/errors/bit_param.bas:3: error: a _BIT parameter is not supported ('X')
$CONSOLE:ONLY
SUB s (x AS _UNSIGNED _BIT * 3)
END SUB
SYSTEM
