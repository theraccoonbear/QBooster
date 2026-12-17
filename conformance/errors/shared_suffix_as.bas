' expect: conformance/errors/shared_suffix_as.bas:7: error: Expected symbol or AS type after variable name
$CONSOLE:ONLY
DIM x$
S
SYSTEM
SUB S
    SHARED x$ AS STRING
END SUB
