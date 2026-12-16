' Evaluation order of FUNCTION, SUB and builtin arguments, nested calls and array subscripts (issue #129)
$CONSOLE:ONLY
' qb64pe passes arguments as C++ call arguments, whose order C++ leaves
' unspecified; g++ on x86-64 (-O0, as qb64pe 4.5.0 builds) evaluates them
' right to left, for FUNCTIONs, SUBs and the libqb calls of builtins alike. A
' variable passed by reference is not evaluated; a copy (in parentheses, or
' converted) is. Subscripts of an array read are a sum of array_check terms,
' left to right. Another C++ compiler could give different output here
' (docs/adr/1129-operand-evaluation-order.md).
DIM SHARED tr AS STRING
DIM i AS INTEGER, r AS SINGLE, s AS STRING, a(40) AS INTEGER, m(3, 3) AS INTEGER, h AS LONG

tr = "": r = T2(T(1), T(2)): PRINT "1 "; tr
tr = "": r = T2((T(1)), (T(2))): PRINT "2 "; tr
tr = "": r = T2(T(1) + 0, T(2) + 0): PRINT "3 "; tr
tr = "": r = T3(T(1), T(2), T(3)): PRINT "4 "; tr
tr = "": S2 T(1), T(2): PRINT "5 "; tr
tr = "": CALL S2(T(1), T(2)): PRINT "6 "; tr
tr = "": r = T(T(1) + T(2)) + T(3): PRINT "7 "; tr
tr = "": r = T2(T(1), T2(T(2), T(3))): PRINT "8 "; tr
tr = "": r = T2(T2(T(1), T(2)), T(3)): PRINT "9 "; tr
tr = "": r = ABS(T(1)) + ABS(T(2)): PRINT "10 "; tr
tr = "": s = MID$("abcdef", T(1), T(2)): PRINT "11 "; tr
tr = "": i = INSTR(T(1), "abcabc", CHR$(96 + T(2))): PRINT "12 "; tr
tr = "": s = STRING$(T(1), T(2) + 64): PRINT "13 "; tr
tr = "": s = LEFT$("abc", T(1)) + RIGHT$("abc", T(2)): PRINT "14 "; tr
tr = "": r = a(T(1)) + a(T(2)): PRINT "15 "; tr
tr = "": r = m(T(1), T(2)): PRINT "16 "; tr
tr = "": r = m(T(1), T(2)) + m(T(3), T(1)): PRINT "17 "; tr
tr = "": r = T2(a(T(1)), a(T(2))): PRINT "18 "; tr
tr = "": s = TS(1) + MID$(TS(2), T(1)): PRINT "19 "; tr

i = 1: PRINT "20 "; T2(i, GI(i)); T2(GI(i), i)
i = 1: PRINT "21 "; T2((i), GI(i)); T2(GI(i), (i))
i = 1: PRINT "22 "; T2(i + 0, GI(i)); T2(GI(i), i + 0)
i = 1: a(1) = 7: a(11) = 9: PRINT "23 "; a(i) + GI(i); GI(i) + a(i)
i = 1: a(1) = 7: a(11) = 9: PRINT "24 "; T2(a(i), GI(i))
i = 1: PRINT "25 "; MID$("abcdefghijklmnopqrstuvwxyz", i, GI(i))
i = 1: PRINT "26 "; MID$("abcdefghijklmnopqrstuvwxyz", GI(i), i)
i = 1: PRINT "27 "; ABS(i) + GI(i); GI(i) + ABS(i)
i = 1: SV i, GI(i)
i = 1: SV GI(i), i

RANDOMIZE 1
PRINT "28 "; INT(RND * 1000) + INT(RND * 1000) * 1000
PRINT "29 "; _RGB32(INT(RND * 255), INT(RND * 255), INT(RND * 255)) AND &HFFFFFF
PRINT "30 "; T2(INT(RND * 9), INT(RND * 9))
h = _NEWIMAGE(8, 8, 32)
tr = "": _FONT T(8), T(h + 11) - 11: PRINT "31 "; tr; _FONT(h)
SYSTEM

FUNCTION T% (n AS INTEGER)
    tr = tr + LTRIM$(STR$(n))
    T% = n
END FUNCTION

FUNCTION TS$ (n AS INTEGER)
    tr = tr + LTRIM$(STR$(n))
    TS$ = "xyz"
END FUNCTION

FUNCTION T2% (a AS INTEGER, b AS INTEGER)
    T2% = a * 100 + b
END FUNCTION

FUNCTION T3% (a AS INTEGER, b AS INTEGER, c AS INTEGER)
    T3% = a * 100 + b * 10 + c
END FUNCTION

SUB S2 (a AS INTEGER, b AS INTEGER)
    tr = tr + "s" + LEFT$("", a + b)
END SUB

SUB SV (a AS SINGLE, b AS SINGLE)
    PRINT "SV"; a; b
END SUB

FUNCTION GI% (x AS INTEGER)
    x = x + 10
    GI% = x
END FUNCTION
