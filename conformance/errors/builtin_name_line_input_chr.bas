' expect: conformance/errors/builtin_name_line_input_chr.bas:4: error: Incorrect number of arguments - Reference: CHR$(code%)
$CONSOLE:ONLY
OPEN "x" FOR INPUT AS #1
LINE INPUT #1, CHR$
SYSTEM
