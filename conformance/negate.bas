' _NEGATE (logical not: -1 for zero, 0 otherwise): values for every numeric operand type, its operand's extent, evaluation, use in IF, loops and assignment
$CONSOLE:ONLY
DIM SHARED tr AS STRING
DIM b AS _BYTE, ub AS _UNSIGNED _BYTE, i AS INTEGER, ui AS _UNSIGNED INTEGER
DIM l AS LONG, ul AS _UNSIGNED LONG, q AS _INTEGER64, uq AS _UNSIGNED _INTEGER64
DIM s AS SINGLE, d AS DOUBLE, f AS _FLOAT, o AS _OFFSET, uo AS _UNSIGNED _OFFSET
DIM k AS LONG, x$

PRINT "lit"; _NEGATE 0; _NEGATE 1; _NEGATE -1; _NEGATE 5; _NEGATE 70000; _NEGATE 0&&
b = -5: PRINT "byte"; _NEGATE b;: b = 0: PRINT _NEGATE b
ub = 200: PRINT "ubyte"; _NEGATE ub;: ub = 0: PRINT _NEGATE ub
i = -300: PRINT "integer"; _NEGATE i;: i = 0: PRINT _NEGATE i
ui = 65535: PRINT "uinteger"; _NEGATE ui;: ui = 0: PRINT _NEGATE ui
l = 65536: PRINT "long"; _NEGATE l;: l = 0: PRINT _NEGATE l
ul = 4000000000: PRINT "ulong"; _NEGATE ul;: ul = 0: PRINT _NEGATE ul
q = 4294967296: PRINT "int64"; _NEGATE q;: q = 0: PRINT _NEGATE q
uq = 5: PRINT "uint64"; _NEGATE uq;: uq = 0: PRINT _NEGATE uq; (_NEGATE uq) / 2; (_NEGATE uq) + 1; _NEGATE (uq - 5)
s = 2.5: PRINT "single"; _NEGATE s;: s = 0: PRINT _NEGATE s
d = -7.25: PRINT "double"; _NEGATE d;: d = 0: PRINT _NEGATE d
f = 3.5: PRINT "float"; _NEGATE f;: f = 0: PRINT _NEGATE f
s = .4: PRINT "single .4"; _NEGATE s
s = .5: PRINT "single .5"; _NEGATE s
s = .6: PRINT "single .6"; _NEGATE s
s = -.5: PRINT "single -.5"; _NEGATE s
s = 1.5: PRINT "single 1.5"; _NEGATE s
PRINT "lit float"; _NEGATE .4; _NEGATE .5; _NEGATE .6; _NEGATE 1.5; _NEGATE -.5; _NEGATE 0.0; _NEGATE .6#; _NEGATE .4##
o = 0: uo = 0: PRINT "offset 0"; _NEGATE o; _NEGATE uo
o = 8: uo = 8: PRINT "offset 8"; _NEGATE o; _NEGATE uo
x$ = "ab": PRINT "len"; _NEGATE LEN(x$); _NEGATE (x$ = "ab"); _NEGATE (x$ = "zz")

k = 4
PRINT "extent 1"; _NEGATE k = 4; _NEGATE k = 5; _NEGATE k - 4; _NEGATE k - 3; _NEGATE k * 0 + 1
PRINT "extent 2"; _NEGATE k > 3 AND 6; _NEGATE k < 3 AND 6; _NEGATE k OR 2; _NEGATE 0 OR 2; _NEGATE 0 XOR 5
PRINT "extent 3"; 6 AND _NEGATE k < 3; 6 OR _NEGATE k; 2 XOR _NEGATE 0; 2 EQV _NEGATE k; 2 IMP _NEGATE 0
PRINT "extent 4"; _NEGATE NOT k; _NEGATE NOT -1; _NEGATE NOT k = 4; _NEGATE -k; _NEGATE (k)
PRINT "extent 5"; (_NEGATE k) + 1; (_NEGATE 0) * 3; -(_NEGATE 0); NOT (_NEGATE 0); NOT (_NEGATE k)
PRINT "extent 6"; _NEGATE (_NEGATE (_NEGATE k)); _NEGATE (_NEGATE k); _NEGATE k ^ 2; _NEGATE k MOD 2; _NEGATE k \ 5
PRINT "extent 7"; _NEGATE k _ANDALSO 1; 1 _ANDALSO _NEGATE 0; _NEGATE 0 _ORELSE 0; 0 _ORELSE _NEGATE k

tr = "": PRINT "eval 1"; _NEGATE T(0); tr
tr = "": PRINT "eval 2"; _NEGATE T(3); tr
tr = "": PRINT "eval 3"; _NEGATE T(1) + T(2); tr
tr = "": PRINT "eval 4"; _NEGATE T(1) AND T(2); tr
tr = "": PRINT "eval 5"; _NEGATE TS(.4); tr

tr = "": IF _NEGATE T(0) THEN PRINT "if 1 then "; tr ELSE PRINT "if 1 else "; tr
tr = "": IF _NEGATE T(7) THEN PRINT "if 2 then "; tr ELSE PRINT "if 2 else "; tr
IF _NEGATE k = 5 THEN PRINT "if 3 then" ELSE PRINT "if 3 else"
x$ = "ab"
IF _NEGATE x$ = "ab" THEN PRINT "if str 1 then" ELSE PRINT "if str 1 else"
IF _NEGATE x$ = "zz" THEN PRINT "if str 2 then" ELSE PRINT "if str 2 else"
k = 0
WHILE _NEGATE k > 2
    k = k + 1
WEND
PRINT "while"; k
k = 0
DO UNTIL _NEGATE k < 3
    k = k + 1
LOOP
PRINT "do until"; k
k = 0
DO
    k = k + 1
LOOP WHILE _NEGATE k = 4
PRINT "loop while"; k
i = _NEGATE 0: l = _NEGATE 9: s = _NEGATE 0: ub = _NEGATE 0: uq = _NEGATE 0
PRINT "assign"; i; l; s; ub; uq
x$ = STR$(_NEGATE 0): PRINT "arg "; x$; ABS(_NEGATE 0); TEN(_NEGATE 0)
SELECT CASE _NEGATE k
    CASE 0: PRINT "select 0"
    CASE ELSE: PRINT "select else"
END SELECT
SYSTEM

FUNCTION T% (v AS INTEGER)
    tr = tr + " t" + LTRIM$(STR$(v))
    T% = v
END FUNCTION

FUNCTION TS! (v AS SINGLE)
    tr = tr + " s"
    TS! = v
END FUNCTION

FUNCTION TEN% (w AS INTEGER)
    TEN% = w * 10
END FUNCTION
