' _ANDALSO: result values for every numeric operand type, which FUNCTION operands are evaluated, use in IF, ELSEIF, WHILE, DO, assignment and arguments
$CONSOLE:ONLY
DIM SHARED tr AS STRING
DIM b AS _BYTE, ub AS _UNSIGNED _BYTE, i AS INTEGER, ui AS _UNSIGNED INTEGER
DIM l AS LONG, ul AS _UNSIGNED LONG, q AS _INTEGER64, uq AS _UNSIGNED _INTEGER64
DIM s AS SINGLE, d AS DOUBLE, f AS _FLOAT, o AS _OFFSET, uo AS _UNSIGNED _OFFSET
DIM n AS INTEGER, k AS LONG, a(3) AS INTEGER, x$

PRINT "lit"; 5 _ANDALSO 3; 0 _ANDALSO 3; 3 _ANDALSO 0; 0 _ANDALSO 0; -1 _ANDALSO -1; 2 _ANDALSO 1
b = -5: PRINT "byte"; b _ANDALSO 1; b _ANDALSO 0; 0 _ANDALSO b; b _ANDALSO b
ub = 200: PRINT "ubyte"; ub _ANDALSO 1; ub _ANDALSO 0; 0 _ANDALSO ub; ub _ANDALSO ub
i = -300: PRINT "integer"; i _ANDALSO 1; i _ANDALSO 0; 0 _ANDALSO i; i _ANDALSO i
ui = 65535: PRINT "uinteger"; ui _ANDALSO 1; ui _ANDALSO 0; 0 _ANDALSO ui; ui _ANDALSO ui
l = 65536: PRINT "long"; l _ANDALSO 1; l _ANDALSO 0; 0 _ANDALSO l; l _ANDALSO l
ul = 4000000000: PRINT "ulong"; ul _ANDALSO 1; ul _ANDALSO 0; 0 _ANDALSO ul; ul _ANDALSO ul
q = 4294967296: PRINT "int64"; q _ANDALSO 1; q _ANDALSO 0; 0 _ANDALSO q; q _ANDALSO q
uq = 5: PRINT "uint64"; uq _ANDALSO 1; uq _ANDALSO 0; 0 _ANDALSO uq; uq _ANDALSO uq; uq _ANDALSO q
uq = 0: PRINT "uint64 0"; uq _ANDALSO uq; uq _ANDALSO 1
uq = 5: PRINT "uint64 ops"; (uq _ANDALSO uq) / 2; (uq _ANDALSO uq) + 1; (uq _ANDALSO uq) * 2; (uq _ANDALSO uq) \ 1
s = 2.5: PRINT "single"; s _ANDALSO 1; s _ANDALSO 0; 0 _ANDALSO s; s _ANDALSO s
d = -7.25: PRINT "double"; d _ANDALSO 1; d _ANDALSO 0; 0 _ANDALSO d; d _ANDALSO d
f = 3.5: PRINT "float"; f _ANDALSO 1; f _ANDALSO 0; 0 _ANDALSO f; f _ANDALSO s
s = .4: PRINT "single .4"; s _ANDALSO 1; 1 _ANDALSO s
s = .5: PRINT "single .5"; s _ANDALSO 1; 1 _ANDALSO s
s = .6: PRINT "single .6"; s _ANDALSO 1; 1 _ANDALSO s
s = -.5: PRINT "single -.5"; s _ANDALSO 1; 1 _ANDALSO s
s = -.6: PRINT "single -.6"; s _ANDALSO 1; 1 _ANDALSO s
s = 1.5: PRINT "single 1.5"; s _ANDALSO 1; 1 _ANDALSO s
d = .5: PRINT "double .5"; d _ANDALSO 1;: d = .50001: PRINT d _ANDALSO 1
PRINT "lit float"; .4 _ANDALSO 1; .5 _ANDALSO 1; .6 _ANDALSO 1; 1.5 _ANDALSO 1; -.5 _ANDALSO 1; 1 _ANDALSO .4#; 1 _ANDALSO .6##
o = 0: uo = 0: PRINT "offset 0"; o _ANDALSO 1; uo _ANDALSO 1; 1 _ANDALSO o
o = 8: uo = 8: PRINT "offset 8"; o _ANDALSO 1; uo _ANDALSO 1; 1 _ANDALSO uo; o _ANDALSO uo; uo _ANDALSO uo
PRINT "mixed"; i _ANDALSO s; ub _ANDALSO d; ul _ANDALSO q; b _ANDALSO uq
x$ = "ab": PRINT "len"; LEN(x$) _ANDALSO 1; (x$ = "ab") _ANDALSO 1; (x$ = "zz") _ANDALSO 1

tr = "": PRINT "eval 1 "; T(1) _ANDALSO T(2); " "; tr
tr = "": PRINT "eval 2 "; T(0) _ANDALSO T(2); " "; tr
tr = "": PRINT "eval 3 "; T(3) _ANDALSO T(0); " "; tr
tr = "": PRINT "eval 4 "; T(1) _ANDALSO T(2) _ANDALSO T(3); " "; tr
tr = "": PRINT "eval 5 "; T(1) _ANDALSO T(0) _ANDALSO T(3); " "; tr
tr = "": PRINT "eval 6 "; T(0) _ANDALSO T(2) _ANDALSO T(3); " "; tr
tr = "": PRINT "eval 7 "; T(1) _ANDALSO (T(0) _ANDALSO T(3)); " "; tr
tr = "": PRINT "eval 8 "; T(2) + T(3) _ANDALSO T(4) * T(5); " "; tr
tr = "": PRINT "eval 9 "; T(1) = 1 _ANDALSO T(2) = 2; " "; tr
tr = "": PRINT "eval 10 "; TS(.4) _ANDALSO T(9); " "; tr
tr = "": PRINT "eval 11 "; TS(.6) _ANDALSO T(9); " "; tr
tr = "": PRINT "eval 12 "; LEN(TX$("ab")) _ANDALSO LEN(TX$("cd")); " "; tr
tr = "": PRINT "eval 13 "; LEN(TX$("")) _ANDALSO LEN(TX$("cd")); " "; tr
n = 1: tr = "": PRINT "eval 14 "; G(n) _ANDALSO G(n); n; tr
n = -1: tr = "": PRINT "eval 15 "; G(n) _ANDALSO G(n); n; tr

tr = "": IF T(1) _ANDALSO T(2) THEN PRINT "if 1 then "; tr ELSE PRINT "if 1 else "; tr
tr = "": IF T(0) _ANDALSO T(2) THEN PRINT "if 2 then "; tr ELSE PRINT "if 2 else "; tr
tr = "": IF T(4) _ANDALSO T(0) THEN PRINT "if 3 then "; tr ELSE PRINT "if 3 else "; tr
tr = ""
IF T(0) _ANDALSO T(1) THEN
    PRINT "elseif 1"
ELSEIF T(2) _ANDALSO T(3) THEN
    PRINT "elseif 2 "; tr
ELSE
    PRINT "elseif 3"
END IF
tr = ""
IF NOT (T(0) _ANDALSO T(1)) THEN PRINT "if not "; tr
x$ = "ab"
IF x$ = "ab" _ANDALSO TX$(x$) <> "" THEN PRINT "if str 1 "; tr ELSE PRINT "if str 1 else "; tr
IF x$ = "zz" _ANDALSO TX$(x$) <> "" THEN PRINT "if str 2 "; tr ELSE PRINT "if str 2 else "; tr
k = 3: tr = ""
WHILE T(k) _ANDALSO T(k - 1)
    k = k - 1
WEND
PRINT "while"; k; tr
k = 3: tr = ""
DO WHILE T(k) _ANDALSO T(k - 1)
    k = k - 1
LOOP
PRINT "do while"; k; tr
k = 0: tr = ""
DO UNTIL T(k) _ANDALSO T(k - 3)
    k = k + 1
LOOP
PRINT "do until"; k; tr
k = 0: tr = ""
DO
    k = k + 1
LOOP WHILE T(k - 2) _ANDALSO T(3 - k)
PRINT "loop while"; k; tr
k = 0: tr = ""
DO
    k = k + 1
LOOP UNTIL T(k - 2) _ANDALSO T(k)
PRINT "loop until"; k; tr

tr = "": i = T(1) _ANDALSO T(2): PRINT "assign 1"; i; tr
tr = "": i = T(0) _ANDALSO T(2): PRINT "assign 2"; i; tr
tr = "": l = T(7) _ANDALSO T(8): PRINT "assign 3"; l; tr
tr = "": s = T(7) _ANDALSO T(8): PRINT "assign 4"; s; tr
tr = "": ub = T(7) _ANDALSO T(8): PRINT "assign 5"; ub; tr
tr = "": uq = T(7) _ANDALSO T(8): PRINT "assign 6"; uq; tr
tr = "": x$ = STR$(T(5) _ANDALSO T(6)): PRINT "arg 1 "; x$; " "; tr
tr = "": PRINT "arg 2"; ABS(T(5) _ANDALSO T(0)); tr
tr = "": PRINT "arg 3"; TEN(T(5) _ANDALSO T(6)); tr
tr = ""
FOR k = 1 TO 3
    IF k > 1 _ANDALSO T(k) THEN PRINT "for"; k; tr
NEXT
tr = ""
SELECT CASE T(1) _ANDALSO T(2)
    CASE -1: PRINT "select -1 "; tr
    CASE ELSE: PRINT "select else "; tr
END SELECT

a(0) = 4: a(1) = 5: a(2) = 6: a(3) = 7
FOR k = 0 TO 5
    IF k <= UBOUND(a) _ANDALSO a(k) > 5 THEN PRINT "guard"; k
NEXT
k = 9
IF k <= 3 _ANDALSO a(k) THEN PRINT "guard bad" ELSE PRINT "guard skipped"
PRINT "guard expr"; k <= 3 _ANDALSO a(k)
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
    IF j <= 3 _ANDALSO gx(j) > 5 THEN PRINT "sub guard bad" ELSE PRINT "sub guard skipped"
    c = j <= 3 _ANDALSO gx(j)
    PRINT "sub guard"; c
    j = 3
    IF j <= 3 _ANDALSO gx(j) > 5 THEN PRINT "sub guard then"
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
    v = v - 1
END FUNCTION

FUNCTION TEN% (w AS INTEGER)
    TEN% = w * 10
END FUNCTION
