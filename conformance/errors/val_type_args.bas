' expect: conformance/errors/val_type_args.bas:3: error: Incorrect number of arguments - Reference: VAL(stringValue$[, numericalType])
$CONSOLE:ONLY
PRINT VAL("1", LONG, LONG)
SYSTEM
