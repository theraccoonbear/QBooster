' DECLARE LIBRARY without a name inside a SUB, and inside an IF in a FUNCTION, as ide_methods.bas writes them: the names are global (callable above the block, from module level and from other procedures) (#635, ADR-1592)
$CONSOLE:ONLY
DIM pid AS LONG
pid = getpid&
PRINT "module:"; pid > 0
set_foreground_window 0
PRINT "drives at module:"; logical_drives&
PRINT "f:"; f&(1); f&(0)
a
b
c
SYSTEM

SUB a
    DECLARE LIBRARY
        FUNCTION getpid& ()
    END DECLARE
    PRINT "a:"; getpid& > 0
END SUB

SUB b
    PRINT "b:"; getpid& > 0; getpid& = getpid&
END SUB

FUNCTION f& (k&)
    local$ = "L"
    IF k& THEN
        DECLARE LIBRARY
            FUNCTION logical_drives& ()
            SUB set_foreground_window (BYVAL hwnd AS _OFFSET)
        END DECLARE
        d = logical_drives&
        set_foreground_window 0
        f& = d + 5
        EXIT FUNCTION
    END IF
    f& = -1
    PRINT local$;
END FUNCTION

SUB c
    DECLARE LIBRARY
        SUB set_foreground_window2 ALIAS "set_foreground_window" (BYVAL hwnd AS _OFFSET)
    END DECLARE
    DIM h AS _OFFSET
    set_foreground_window2 h
    PRINT "c:"; logical_drives&
END SUB
