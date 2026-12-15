' expect: conformance/errors/dim_shared_in_sub.bas:4: error: DIM SHARED is only allowed at module level
$CONSOLE:ONLY
SUB S
    DIM SHARED x AS INTEGER
END SUB
