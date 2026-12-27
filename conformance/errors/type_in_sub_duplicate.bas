' expect: conformance/errors/type_in_sub_duplicate.bas:8: error: Name already in use (PT)
$CONSOLE:ONLY
TYPE pt
    x AS LONG
END TYPE
SYSTEM
SUB S
    TYPE pt
        y AS LONG
    END TYPE
END SUB
