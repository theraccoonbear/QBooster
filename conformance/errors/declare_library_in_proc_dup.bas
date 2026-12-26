' expect: conformance/errors/declare_library_in_proc_dup.bas:9: error: GETPID is already defined
$CONSOLE:ONLY
DECLARE LIBRARY
    FUNCTION getpid& ()
END DECLARE
a
SUB a
    DECLARE LIBRARY
        FUNCTION getpid& ()
    END DECLARE
END SUB
