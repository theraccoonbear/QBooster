' expect: conformance/errors/declare_library_unnamed_signature.bas:4: error: DECLARE LIBRARY without a library name: FUNCTION GETPID does not match the parameters of the runtime's getpid
$CONSOLE:ONLY
DECLARE LIBRARY
    FUNCTION getpid% ()
END DECLARE
PRINT getpid
