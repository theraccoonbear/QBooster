' expect: conformance/errors/declare_library_unknown.bas:3: error: DECLARE LIBRARY "no_such_lib": the runtime has no library of that name; native library bindings are excluded (ADR-1317)
$CONSOLE:ONLY
DECLARE LIBRARY "no_such_lib"
    FUNCTION nsl_f& (BYVAL a AS LONG)
END DECLARE
PRINT nsl_f(1)
