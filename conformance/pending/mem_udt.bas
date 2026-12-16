' _MEM of TYPE values, TYPE elements and arrays of a TYPE: packed layout sizes and the TYPE code. Pending: qbooster's TYPEs are C structs (ADR-0015), so the sizes and offsets differ
$CONSOLE:ONLY
TYPE T
    a AS LONG
    b AS DOUBLE
    s AS STRING * 3
END TYPE
DIM t AS T, ta(1 TO 3) AS T
DIM m AS _MEM
m = _MEM(t): PRINT m.SIZE; m.TYPE; m.ELEMENTSIZE
m = _MEM(t.b): PRINT m.SIZE; m.TYPE; m.ELEMENTSIZE
m = _MEM(t.s): PRINT m.SIZE; m.TYPE; m.ELEMENTSIZE
m = _MEM(ta()): PRINT m.SIZE; m.TYPE; m.ELEMENTSIZE
m = _MEM(ta(2)): PRINT m.SIZE; m.TYPE; m.ELEMENTSIZE
t.a = 1: t.b = 2: t.s = "xyz"
m = _MEM(t)
PRINT _MEMGET(m, m.OFFSET, LONG); _MEMGET(m, m.OFFSET + 4, DOUBLE); _MEMGET(m, m.OFFSET + 12, _UNSIGNED _BYTE)
SYSTEM
