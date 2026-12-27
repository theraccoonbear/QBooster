' STRING * n SUB parameters: a literal, a variable string and a fixed string passed in, assignment, LEN, comparison
$CONSOLE:ONLY
DIM v AS STRING, f5 AS STRING * 5, f2 AS STRING * 2
v = "wxyzwxyz"
f5 = "12345"
f2 = "ab"
PRINT "literal"
p1 "abcdefgh"
PRINT "variable"
p1 v
PRINT "back"; v
PRINT "fixed 5"
p1 f5
PRINT "back ["; f5; "]"
PRINT "fixed 2"
p1 f2
PRINT "back ["; f2; "]"
PRINT "expr"
p1 v + "!"
SYSTEM

SUB p1 (a AS STRING * 3)
    PRINT "["; a; "]"; LEN(a)
    PRINT a = "abc", a = "ab", a > "abb", a < "b"
    a = "QQ"
    PRINT "["; a; "]"; LEN(a)
    a = "123456"
    PRINT "["; a; "]"; LEN(a)
END SUB
