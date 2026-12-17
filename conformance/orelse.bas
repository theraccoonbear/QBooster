' _ORELSE: result values for every numeric operand type, which FUNCTION operands are evaluated, use in IF, ELSEIF, WHILE, DO, assignment and arguments
$CONSOLE:ONLY
DIM SHARED tr AS STRING
DIM b AS _BYTE, ub AS _UNSIGNED _BYTE, i AS INTEGER, ui AS _UNSIGNED INTEGER
DIM l AS LONG, ul AS _UNSIGNED LONG, q AS _INTEGER64, uq AS _UNSIGNED _INTEGER64
DIM s AS SINGLE, d AS DOUBLE, f AS _FLOAT, o AS _OFFSET, uo AS _UNSIGNED _OFFSET
DIM n AS INTEGER, k AS LONG, a(3) AS INTEGER, x$

PRINT "lit"; 5 _ORELSE 3; 0 _ORELSE 3; 3 _ORELSE 0; 0 _ORELSE 0; -1 _ORELSE -1; 2 _ORELSE 1
b = -5: PRINT "byte"; b _ORELSE 1; b _ORELSE 0; 0 _ORELSE b; b _ORELSE b; 0 _ORELSE (b + 5)
ub = 200: PRINT "ubyte"; ub _ORELSE 1; ub _ORELSE 0; 0 _ORELSE ub; ub _ORELSE ub
i = -300: PRINT "integer"; i _ORELSE 1; i _ORELSE 0; 0 _ORELSE i; i _ORELSE i
ui = 65535: PRINT "uinteger"; ui _ORELSE 1; ui _ORELSE 0; 0 _ORELSE ui; ui _ORELSE ui
l = 65536: PRINT "long"; l _ORELSE 1; l _ORELSE 0; 0 _ORELSE l; l _ORELSE l
ul = 4000000000: PRINT "ulong"; ul _ORELSE 1; ul _ORELSE 0; 0 _ORELSE ul; ul _ORELSE ul
q = 4294967296: PRINT "int64"; q _ORELSE 1; q _ORELSE 0; 0 _ORELSE q; q _ORELSE q
uq = 5: PRINT "uint64"; uq _ORELSE 1; uq _ORELSE 0; 0 _ORELSE uq; uq _ORELSE uq; uq _ORELSE q
uq = 0: PRINT "uint64 0"; uq _ORELSE uq; uq _ORELSE 1
uq = 5: PRINT "uint64 ops"; (uq _ORELSE uq) / 2; (uq _ORELSE uq) + 1; (uq _ORELSE uq) * 2; (uq _ORELSE uq) \ 1
s = 2.5: PRINT "single"; s _ORELSE 1; s _ORELSE 0; 0 _ORELSE s; s _ORELSE s
d = -7.25: PRINT "double"; d _ORELSE 1; d _ORELSE 0; 0 _ORELSE d; d _ORELSE d
f = 3.5: PRINT "float"; f _ORELSE 1; f _ORELSE 0; 0 _ORELSE f; f _ORELSE s
s = .4: PRINT "single .4"; s _ORELSE 0; 0 _ORELSE s
s = .5: PRINT "single .5"; s _ORELSE 0; 0 _ORELSE s
s = .6: PRINT "single .6"; s _ORELSE 0; 0 _ORELSE s
s = -.5: PRINT "single -.5"; s _ORELSE 0; 0 _ORELSE s
s = -.6: PRINT "single -.6"; s _ORELSE 0; 0 _ORELSE s
s = 1.5: PRINT "single 1.5"; s _ORELSE 0; 0 _ORELSE s
PRINT "lit float"; .4 _ORELSE 0; .5 _ORELSE 0; .6 _ORELSE 0; 1.5 _ORELSE 0; 2.5 _ORELSE 0; -.5 _ORELSE 0; 0 _ORELSE .4#; 0 _ORELSE .6##
o = 0: uo = 0: PRINT "offset 0"; o _ORELSE 0; uo _ORELSE 0; o _ORELSE 1; uo _ORELSE 1; 0 _ORELSE uo
o = 8: uo = 8: PRINT "offset 8"; o _ORELSE 0; uo _ORELSE 0; 0 _ORELSE o; o _ORELSE uo; uo _ORELSE uo
PRINT "mixed"; i _ORELSE s; ub _ORELSE d; ul _ORELSE q; b _ORELSE uq
x$ = "ab": PRINT "len"; LEN(x$) _ORELSE 0; (x$ = "ab") _ORELSE 0; (x$ = "zz") _ORELSE 0

tr = "": PRINT "eval 1 "; T(1) _ORELSE T(2); " "; tr
tr = "": PRINT "eval 2 "; T(0) _ORELSE T(2); " "; tr
tr = "": PRINT "eval 3 "; T(0) _ORELSE T(0); " "; tr
tr = "": PRINT "eval 4 "; T(0) _ORELSE T(0) _ORELSE T(3); " "; tr
tr = "": PRINT "eval 5 "; T(0) _ORELSE T(2) _ORELSE T(3); " "; tr
tr = "": PRINT "eval 6 "; T(1) _ORELSE T(2) _ORELSE T(3); " "; tr
tr = "": PRINT "eval 7 "; T(0) _ORELSE (T(0) _ORELSE T(3)); " "; tr
tr = "": PRINT "eval 8 "; T(2) - T(2) _ORELSE T(4) * T(5); " "; tr
tr = "": PRINT "eval 9 "; T(1) = 2 _ORELSE T(2) = 2; " "; tr
tr = "": PRINT "eval 10 "; TS(.4) _ORELSE T(9); " "; tr
tr = "": PRINT "eval 11 "; TS(.6) _ORELSE T(9); " "; tr
tr = "": PRINT "eval 12 "; LEN(TX$("ab")) _ORELSE LEN(TX$("cd")); " "; tr
tr = "": PRINT "eval 13 "; LEN(TX$("")) _ORELSE LEN(TX$("cd")); " "; tr
n = 1: tr = "": PRINT "eval 14 "; G(n) _ORELSE G(n); n; tr
n = 0: tr = "": PRINT "eval 15 "; G(n) _ORELSE G(n); n; tr

tr = "": IF T(1) _ORELSE T(2) THEN PRINT "if 1 then "; tr ELSE PRINT "if 1 else "; tr
tr = "": IF T(0) _ORELSE T(2) THEN PRINT "if 2 then "; tr ELSE PRINT "if 2 else "; tr
tr = "": IF T(0) _ORELSE T(0) THEN PRINT "if 3 then "; tr ELSE PRINT "if 3 else "; tr
tr = ""
IF T(0) _ORELSE T(0) THEN
    PRINT "elseif 1"
ELSEIF T(0) _ORELSE T(3) THEN
    PRINT "elseif 2 "; tr
ELSE
    PRINT "elseif 3"
END IF
tr = ""
IF NOT (T(0) _ORELSE T(0)) THEN PRINT "if not "; tr
x$ = "ab"
IF x$ = "ab" _ORELSE TX$(x$) <> "" THEN PRINT "if str 1 "; tr ELSE PRINT "if str 1 else "; tr
IF x$ = "zz" _ORELSE TX$(x$) <> "" THEN PRINT "if str 2 "; tr ELSE PRINT "if str 2 else "; tr
k = 3: tr = ""
WHILE T(k > 1) _ORELSE T(k = 1)
    k = k - 1
WEND
PRINT "while"; k; tr
k = 3: tr = ""
DO WHILE T(k > 1) _ORELSE T(k = 1)
    k = k - 1
LOOP
PRINT "do while"; k; tr
k = 0: tr = ""
DO UNTIL T(k = 2) _ORELSE T(0)
    k = k + 1
LOOP
PRINT "do until"; k; tr
k = 0: tr = ""
DO
    k = k + 1
LOOP WHILE T(k - 2) _ORELSE T(0)
PRINT "loop while"; k; tr
k = 0: tr = ""
DO
    k = k + 1
LOOP UNTIL T(0) _ORELSE T(k - 2)
PRINT "loop until"; k; tr

tr = "": i = T(1) _ORELSE T(2): PRINT "assign 1"; i; tr
tr = "": i = T(0) _ORELSE T(0): PRINT "assign 2"; i; tr
tr = "": l = T(0) _ORELSE T(8): PRINT "assign 3"; l; tr
tr = "": s = T(0) _ORELSE T(8): PRINT "assign 4"; s; tr
tr = "": ub = T(7) _ORELSE T(8): PRINT "assign 5"; ub; tr
tr = "": uq = T(0) _ORELSE T(8): PRINT "assign 6"; uq; tr
tr = "": x$ = STR$(T(0) _ORELSE T(6)): PRINT "arg 1 "; x$; " "; tr
tr = "": PRINT "arg 2"; ABS(T(0) _ORELSE T(0)); tr
tr = "": PRINT "arg 3"; TEN(T(5) _ORELSE T(6)); tr
tr = ""
FOR k = 1 TO 3
    IF k = 2 _ORELSE T(k) = 3 THEN PRINT "for"; k; tr
NEXT
tr = ""
SELECT CASE T(0) _ORELSE T(2)
    CASE -1: PRINT "select -1 "; tr
    CASE ELSE: PRINT "select else "; tr
END SELECT

a(0) = 4: a(1) = 5: a(2) = 6: a(3) = 7
FOR k = 0 TO 5
    IF k > UBOUND(a) _ORELSE a(k) < 6 THEN PRINT "guard"; k
NEXT
k = 9
IF k > 3 _ORELSE a(k) THEN PRINT "guard skipped" ELSE PRINT "guard bad"
PRINT "guard expr"; k > 3 _ORELSE a(k)
GuardSub
SYSTEM

SUB GuardSub
    DIM gx(3) AS INTEGER, j AS INTEGER, c AS INTEGER
    gx(3) = 9
    j = 3
    c = gx(j)
    c = gx(j) + 1
    PRINT "sub guard"; c
    j = 7
    IF j > 3 _ORELSE gx(j) > 5 THEN PRINT "sub guard skipped" ELSE PRINT "sub guard bad"
    c = j > 3 _ORELSE gx(j)
    PRINT "sub guard"; c
    j = 3
    IF j > 3 _ORELSE gx(j) > 5 THEN PRINT "sub guard then"
    c = gx(j) - 1
    PRINT "sub guard"; c
END SUB

FUNCTION T% (v AS INTEGER)
    tr = tr + LTRIM$(STR$(v)) + ","
    T% = v
END FUNCTION

FUNCTION TS! (v AS SINGLE)
    tr = tr + "s,"
    TS! = v
END FUNCTION

FUNCTION TX$ (v AS STRING)
    tr = tr + "[" + v + "],"
    TX$ = v
END FUNCTION

FUNCTION G% (v AS INTEGER)
    tr = tr + "g" + LTRIM$(STR$(v)) + ","
    G% = v
    v = v + 1
END FUNCTION

FUNCTION TEN% (w AS INTEGER)
    TEN% = w * 10
END FUNCTION
