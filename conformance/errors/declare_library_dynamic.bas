' expect: conformance/errors/declare_library_dynamic.bas:3: error: DECLARE DYNAMIC LIBRARY is not supported: native library bindings are excluded (ADR-1317)
$CONSOLE:ONLY
DECLARE DYNAMIC LIBRARY "declare_library_shim"
    FUNCTION dls_ticks&
END DECLARE
PRINT dls_ticks
