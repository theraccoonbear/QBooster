' expect: conformance/errors/varptr_param.bas:9: error: VARPTR$ of a SUB or FUNCTION parameter is not supported: qb64pe cannot compile it
$CONSOLE:ONLY
DIM v AS LONG
Work v
SYSTEM

SUB Work (n AS LONG)
    DIM s AS STRING
    s = VARPTR$(n)
END SUB
