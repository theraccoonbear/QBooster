' DECLARE LIBRARY without a name: set_foreground_window and logical_drives, as the IDE sources declare them; neither does anything off Windows (ADR-1592)
$CONSOLE:ONLY
DECLARE LIBRARY
    SUB set_foreground_window (BYVAL hwnd AS _OFFSET)
END DECLARE

DECLARE LIBRARY
    FUNCTION logical_drives& ()
END DECLARE

DECLARE LIBRARY
    FUNCTION getpid& ()
    SUB set_foreground_window2 ALIAS "set_foreground_window" (BYVAL hwnd AS _OFFSET)
    FUNCTION drives& ALIAS "logical_drives" ()
END DECLARE

DIM d AS LONG, h AS _OFFSET
d = logical_drives&
PRINT d
set_foreground_window 0
CALL set_foreground_window(123)
set_foreground_window h
set_foreground_window2 -1
PRINT logical_drives&; drives&; logical_drives& = drives&
PRINT getpid& > 0
SYSTEM
