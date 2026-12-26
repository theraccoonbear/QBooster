' a SUB and a FUNCTION line in a named DECLARE LIBRARY block, ending with END DECLARE, leave the scope of a later DIM SHARED TYPE variable and a dotted name alone (#634)
$CONSOLE:ONLY
TYPE t
    cn AS STRING * 8
END TYPE
DIM SHARED before AS t
DECLARE LIBRARY "declare_library_shim"
    SUB dls_tick
    FUNCTION dls_ticks&
END DECLARE
DIM SHARED after AS t
before.cn = "one"
after.cn = "two"
x.y = 3
dls_tick
PRINT dls_ticks&
show
SYSTEM
SUB show
    a$ = before.cn
    b$ = after.cn
    PRINT a$; b$; x.y
END SUB
