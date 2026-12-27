' expect: conformance/errors/varptr_field.bas:8: error: VARPTR$ of a TYPE element is not supported: qb64pe gives the offset of the TYPE variable, not of the element
$CONSOLE:ONLY
TYPE T
    a AS INTEGER
    b AS INTEGER
END TYPE
DIM v AS T, s AS STRING
s = VARPTR$(v.b)
SYSTEM
