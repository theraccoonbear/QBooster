' expect: conformance/errors/type_paren_arg.bas:7: error: argument 1 of HEAL: a TYPE argument cannot be in parentheses
$CONSOLE:ONLY
TYPE Pt
    a AS INTEGER
END TYPE
DIM e AS Pt
Heal (e)

SUB Heal (t AS Pt)
    t.a = 5
END SUB
