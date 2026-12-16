' expect: conformance/errors/label_other_scope.bas:8: error: label 'TGT' is not defined in this SUB or FUNCTION
$CONSOLE:ONLY
S
SYSTEM
tgt:
PRINT 1
SUB S
    GOTO tgt
END SUB
