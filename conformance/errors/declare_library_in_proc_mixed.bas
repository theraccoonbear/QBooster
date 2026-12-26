' expect: conformance/errors/declare_library_in_proc_mixed.bas:8: error: DECLARE LIBRARY without a library name: FUNCTION GETUID is not allowed; only getpid, set_foreground_window and logical_drives are (ADR-1592)
$CONSOLE:ONLY
a
FUNCTION a&
    IF 1 THEN
        DECLARE LIBRARY
            FUNCTION getpid& ()
            FUNCTION getuid& ()
        END DECLARE
    END IF
END FUNCTION
