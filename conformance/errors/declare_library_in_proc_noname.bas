' expect: conformance/errors/declare_library_in_proc_noname.bas:5: error: DECLARE LIBRARY without a library name is not supported: native library bindings are excluded (ADR-1317)
$CONSOLE:ONLY
a
SUB a
    DECLARE LIBRARY
        FUNCTION getuid& ()
    END DECLARE
    PRINT getuid&
END SUB
