' expect: conformance/errors/declare_library_customtype.bas:3: error: DECLARE CUSTOMTYPE LIBRARY is not supported: native library bindings are excluded (ADR-1317)
$CONSOLE:ONLY
DECLARE CUSTOMTYPE LIBRARY
    FUNCTION getpid&
END DECLARE
PRINT getpid
