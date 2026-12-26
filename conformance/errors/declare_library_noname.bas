' expect: conformance/errors/declare_library_noname.bas:3: error: DECLARE LIBRARY without a library name is not supported: native library bindings are excluded (ADR-1317)
$CONSOLE:ONLY
DECLARE LIBRARY
    FUNCTION getuid&
END DECLARE
PRINT getuid
