' expect: conformance/errors/declare_library_no_function.bas:4: error: DECLARE LIBRARY "declare_library_shim": the runtime's library has no dls_sub
$CONSOLE:ONLY
DECLARE LIBRARY "declare_library_shim"
    FUNCTION dl_sub& ALIAS "dls_sub" (BYVAL a AS LONG, BYVAL b AS LONG)
END DECLARE
PRINT dl_sub(3, 1)
