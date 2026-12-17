' expect: conformance/errors/select_no_case.bas:4: error: Expected CASE or EVERYCASE
$CONSOLE:ONLY
i = 1
SELECT i
    CASE 1
        PRINT "one"
END SELECT
SYSTEM
