' expect: conformance/errors/declare_library_signature.bas:4: error: DECLARE LIBRARY "declare_library_shim": FUNCTION DL_ADD does not match the parameters of the runtime's dls_add
$CONSOLE:ONLY
DECLARE LIBRARY "declare_library_shim"
    FUNCTION dl_add& ALIAS "dls_add" (a AS LONG, BYVAL b AS LONG)
END DECLARE
PRINT dl_add(3, 1)
