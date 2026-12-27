' expect: conformance/errors/declare_library_unnamed_mixed.bas:5: error: DECLARE LIBRARY without a library name: FUNCTION GETUID is not allowed; only getpid, set_foreground_window and logical_drives are (ADR-1592)
$CONSOLE:ONLY
DECLARE LIBRARY
    FUNCTION getpid& ()
    FUNCTION getuid& ()
END DECLARE
PRINT getpid, getuid
