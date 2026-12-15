' expect: conformance/errors/resume_in_sub.bas:4: error: RESUME is only supported at module level (in the error handler)
$CONSOLE:ONLY
SUB S
    RESUME NEXT
END SUB
