' expect: conformance/errors/declare_library_static.bas:3: error: DECLARE STATIC LIBRARY is not supported: native library bindings are excluded (ADR-1317)
$CONSOLE:ONLY
DECLARE STATIC LIBRARY "declare_library_shim"
    FUNCTION dls_ticks&
END DECLARE
PRINT dls_ticks
