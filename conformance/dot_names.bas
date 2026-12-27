' A dotted name is one plain variable name when no TYPE variable of that prefix is in scope: suffixes, nesting, arrays, DIM, STATIC, SHARED, FOR, spaces around the dot
$CONSOLE:ONLY
path.exe$ = "ls"
path.source$ = "src"
num.typ = 5
t.path.exe$ = "nested"
a.b% = 7
a.b& = 8
a.b# = 2.5
a.b = 1.25
PRINT path.exe$; path.source$; num.typ; t.path.exe$
PRINT a.b%; a.b&; a.b#; a.b
PRINT path.exe$ + path.source$
PRINT LEN(path.exe$); num.typ * 2 + 1
DIM d.arr(3) AS INTEGER
d.arr(2) = 30
DIM s.str$(2)
s.str$(1) = "one"
PRINT d.arr(2); d.arr(1); s.str$(1); "["; s.str$(2); "]"
DIM e.l AS LONG
DIM f.s AS STRING
DIM g.u AS _UNSIGNED _BYTE
e.l = 123456: f.s = "abc": g.u = 200
PRINT e.l; f.s; g.u
DIM AS LONG h.i, h.j
h.i = 3: h.j = 4
PRINT h.i + h.j
DIM SHARED sh.v AS LONG
sh.v = 99
FOR k.i = 1 TO 3
    PRINT k.i;
NEXT
PRINT
x . y = 6
PRINT x.y
SetShared
PRINT sh.v; path.exe$
SYSTEM

SUB SetShared
    STATIC st.cnt AS LONG
    st.cnt = st.cnt + 1
    sh.v = sh.v + st.cnt
    path.exe$ = "inner"
    PRINT path.exe$
END SUB
