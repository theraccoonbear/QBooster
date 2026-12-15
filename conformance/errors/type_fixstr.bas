' expect: conformance/errors/type_fixstr.bas:4: error: STRING * n elements in a TYPE are not supported yet ('NAME')
$CONSOLE:ONLY
TYPE Rec
    name AS STRING * 8
END TYPE
