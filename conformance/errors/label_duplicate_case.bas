' expect: conformance/errors/label_duplicate_case.bas:8: error: duplicate label 'HERE'
$CONSOLE:ONLY
S
SYSTEM
SUB S
    here:
    PRINT 1
    HERE:
END SUB
