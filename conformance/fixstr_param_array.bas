' STRING * n array parameters: bounds, element assignment padded and cut, comparisons, LEN, PRINT, passing on, an element passed by reference, REDIM _PRESERVE in the caller
$CONSOLE:ONLY
CONST W = 4
DIM f(1 TO 3) AS STRING * 3
DIM g(0 TO 2) AS STRING * W
DIM h(5) AS STRING * 3
f(1) = "ab"
f(2) = "abcdef"
f(3) = "zz"
g(0) = "w"
g(1) = "xyzxyz"
g(2) = "q"
PRINT "f"
show f()
PRINT "g"
showw g()
PRINT "element by reference"
elem f(1)
PRINT "["; f(1); "]"
PRINT "after fill"
fill f()
show f()
fill h()
PRINT "h"
FOR i = 0 TO 5
    PRINT i; "["; h(i); "]"; LEN(h(i))
NEXT
PRINT "passed on"
outer f()
show f()
REDIM r(2) AS STRING * 3
r(1) = "keep"
grow r()
PRINT UBOUND(r); "["; r(1); "]["; r(4); "]"
SYSTEM

SUB show (a() AS STRING * 3)
    DIM i AS INTEGER
    PRINT LBOUND(a); UBOUND(a)
    FOR i = LBOUND(a) TO UBOUND(a)
        PRINT i; "["; a(i); "]"; LEN(a(i)); a(i) = "ab"; a(i) < "b"; a(i) >= "abc"
    NEXT
END SUB

SUB showw (a() AS STRING * W)
    DIM i AS INTEGER
    FOR i = LBOUND(a) TO UBOUND(a)
        PRINT i; "["; a(i); "]"; LEN(a(i))
    NEXT
END SUB

SUB elem (x AS STRING * 3)
    PRINT "["; x; "]"; LEN(x)
    x = "123456"
END SUB

SUB fill (a() AS STRING * 3)
    DIM i AS INTEGER
    FOR i = LBOUND(a) TO UBOUND(a)
        a(i) = STR$(i * 111)
    NEXT
END SUB

SUB outer (a() AS STRING * 3)
    inner a()
    a(UBOUND(a)) = "last"
END SUB

SUB inner (b() AS STRING * 3)
    b(LBOUND(b)) = "first"
END SUB

SUB grow (a() AS STRING * 3)
    REDIM _PRESERVE a(4) AS STRING * 3
    a(4) = "tail"
END SUB
