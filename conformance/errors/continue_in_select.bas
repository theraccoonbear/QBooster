' expect: conformance/errors/continue_in_select.bas:7: error: _CONTINUE outside DO..LOOP/FOR..NEXT/WHILE..WEND block
$CONSOLE:ONLY
DIM i AS INTEGER
i = 1
SELECT CASE i
    CASE 1
        _Continue
END SELECT
