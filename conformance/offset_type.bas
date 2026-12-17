' Probes the _OFFSET function of TYPE values whose packed layout needs no padding: elements at their packed offsets, arrays of a TYPE, nested TYPE values, _MEM's OFFSET
$CONSOLE:ONLY
TYPE Pt
    x AS LONG
    y AS LONG
END TYPE
TYPE Rec
    d AS DOUBLE
    p AS Pt
    i AS INTEGER
    s AS STRING * 2
    l AS LONG
END TYPE
DIM r AS Rec, ra(2) AS Rec
DIM m AS _MEM
PRINT _OFFSET(r) > 0; _OFFSET(r.d) = _OFFSET(r)
PRINT _OFFSET(r.p) - _OFFSET(r); _OFFSET(r.p.y) - _OFFSET(r); _OFFSET(r.i) - _OFFSET(r); _OFFSET(r.l) - _OFFSET(r)
PRINT _OFFSET(r.p) - _OFFSET(r.d); _OFFSET(r.p.y) - _OFFSET(r.p)
PRINT _OFFSET(ra(2)) - _OFFSET(ra(1)); _OFFSET(ra(1).l) - _OFFSET(ra(0)); _OFFSET(ra(2).p) - _OFFSET(ra(0))
m = _MEM(r): PRINT m.OFFSET = _OFFSET(r): _MEMFREE m
m = _MEM(ra(1)): PRINT m.OFFSET = _OFFSET(ra(1)): _MEMFREE m
Show r
SYSTEM

SUB Show (v AS Rec)
    SHARED r AS Rec
    PRINT _OFFSET(v) = _OFFSET(r); _OFFSET(v.l) - _OFFSET(v)
END SUB
