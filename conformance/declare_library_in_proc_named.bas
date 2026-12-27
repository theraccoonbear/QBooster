' DECLARE LIBRARY "name" inside a SUB: its SUB and FUNCTION are global too, callable from module level above the SUB and from another procedure (#635)
$CONSOLE:ONLY
dls_tick
PRINT dls_ticks&
setup
other
SYSTEM

SUB setup
    DECLARE LIBRARY "declare_library_shim"
        SUB dls_tick
        FUNCTION dls_ticks&
    END DECLARE
    dls_tick
    PRINT dls_ticks&
END SUB

SUB other
    dls_tick
    PRINT dls_ticks&
END SUB
