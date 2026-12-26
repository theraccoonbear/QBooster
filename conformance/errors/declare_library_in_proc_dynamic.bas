' expect: conformance/errors/declare_library_in_proc_dynamic.bas:5: error: DECLARE DYNAMIC LIBRARY is not supported: native library bindings are excluded (ADR-1317)
$CONSOLE:ONLY
a
SUB a
    DECLARE DYNAMIC LIBRARY "declare_library_shim"
        FUNCTION dls_ticks&
    END DECLARE
END SUB
