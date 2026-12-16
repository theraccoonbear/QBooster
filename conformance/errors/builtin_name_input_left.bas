' expect: conformance/errors/builtin_name_input_left.bas:4: error: Incorrect number of arguments - Reference: LEFT$(stringValue$, numberOfCharacters%)
$CONSOLE:ONLY
OPEN "x" FOR INPUT AS #1
INPUT #1, LEFT$
SYSTEM
