' expect: conformance/errors/on_label_undefined.bas:3: error: label 'NOWHERE' is not defined
$CONSOLE:ONLY
ON 1 GOSUB here, nowhere
here:
RETURN
