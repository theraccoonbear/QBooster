' expect: conformance/errors/declare_library_unnamed_mixed_first.bas:4: error: DECLARE LIBRARY without a library name: SUB OPEN_THING is not allowed; only getpid, set_foreground_window and logical_drives are (ADR-1592)
$CONSOLE:ONLY
DECLARE LIBRARY
    SUB open_thing
    FUNCTION getpid&
END DECLARE
open_thing
