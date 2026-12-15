' expect: conformance/errors/return_label_in_sub.bas:6: error: RETURN with a label is not allowed inside a SUB or FUNCTION
$CONSOLE:ONLY
landed:
SUB S
    GOSUB here
    RETURN landed
    here:
END SUB
