' expect: conformance/errors/gosub_undefined.bas:5: error: label 'THERE' is not defined in this SUB or FUNCTION
$CONSOLE:ONLY
there:
SUB S
    GOSUB there
END SUB
