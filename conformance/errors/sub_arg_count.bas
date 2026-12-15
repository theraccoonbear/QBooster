' expect: conformance/errors/sub_arg_count.bas:3: error: SUB TWICE takes 1 argument, got 2
$CONSOLE:ONLY
Twice 1, 2
SUB Twice (n AS INTEGER)
    PRINT n * 2
END SUB
