' expect: conformance/errors/declare_library_unnamed_signature_byval.bas:4: error: DECLARE LIBRARY without a library name: SUB SET_FOREGROUND_WINDOW does not match the parameters of the runtime's set_foreground_window
$CONSOLE:ONLY
DECLARE LIBRARY
    SUB set_foreground_window (hwnd AS _OFFSET)
END DECLARE
set_foreground_window 0
