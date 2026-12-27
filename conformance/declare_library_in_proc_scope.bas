' a DECLARE LIBRARY block inside a SUB leaves the SUB's local TYPE variables, and a later DIM SHARED one, usable with dotted names (#634, #635)
$CONSOLE:ONLY
TYPE t
    cn AS STRING * 8
    n AS LONG
END TYPE
DIM SHARED g AS t
g.cn = "glob"
show
SYSTEM
SUB show
    DIM l AS t
    l.cn = "loc"
    l.n = 4
    DECLARE LIBRARY
        FUNCTION getpid& ()
    END DECLARE
    d$ = l.cn
    PRINT d$; l.n; getpid& > 0
    e$ = g.cn
    PRINT e$
END SUB
