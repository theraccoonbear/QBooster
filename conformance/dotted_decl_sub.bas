' a SUB line in an unnamed DECLARE LIBRARY block does not open a procedure: a later DIM SHARED TYPE variable is still shared (#634)
$CONSOLE:ONLY
DECLARE LIBRARY
    SUB set_foreground_window (BYVAL hwnd AS _OFFSET)
END DECLARE
TYPE t
    cn AS STRING * 8
END TYPE
DIM SHARED id AS t
id.cn = "abc"
set_foreground_window 0
show
SYSTEM
SUB show
    d$ = id.cn
    PRINT d$
END SUB
