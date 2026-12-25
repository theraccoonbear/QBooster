' LSET and RSET on ordinary strings: the length stays, shorter text is padded with spaces, longer text is cut off on the right; fixed-length strings, array elements and empty strings
$CONSOLE:ONLY
DIM x AS STRING * 8, y AS STRING * 1, z AS STRING * 3
DIM s AS STRING, e AS STRING, a(2) AS STRING, f(1) AS STRING * 4
DIM t AS STRING
s = "12345"
LSET s = "ab"
PRINT "["; s; "]"; LEN(s)
RSET s = "ab"
PRINT "["; s; "]"; LEN(s)
LSET s = "abcdefgh"
PRINT "["; s; "]"; LEN(s)
s = "12345"
RSET s = "abcdefgh"
PRINT "["; s; "]"; LEN(s)
s = "12345"
LSET s = ""
PRINT "["; s; "]"; LEN(s)
s = "12345"
RSET s = ""
PRINT "["; s; "]"; LEN(s)
s = "12345"
LSET s = "abcde"
PRINT "["; s; "]"
RSET s = "vwxyz"
PRINT "["; s; "]"
PRINT "empty target"
LSET e = "abc"
PRINT "["; e; "]"; LEN(e)
RSET e = "abc"
PRINT "["; e; "]"; LEN(e)
PRINT "fixed"
x = "........"
LSET x = "hi"
PRINT "["; x; "]"
x = "........"
RSET x = "hi"
PRINT "["; x; "]"
LSET x = "123456789"
PRINT "["; x; "]"
RSET x = "123456789"
PRINT "["; x; "]"
LSET x = ""
PRINT "["; x; "]"
RSET x = "12345678"
PRINT "["; x; "]"
y = "-"
LSET y = "ab"
PRINT "["; y; "]"
RSET y = "ab"
PRINT "["; y; "]"
z = "..."
RSET z = "a"
PRINT "["; z; "]"
LSET z = "a"
PRINT "["; z; "]"
PRINT "elements"
a(1) = "1234"
LSET a(1) = "ab"
RSET a(2) = "ab"
PRINT "["; a(1); "]["; a(2); "]["; a(0); "]"
a(2) = "wxyz"
RSET a(2) = "ab"
PRINT "["; a(2); "]"
f(1) = "...."
LSET f(1) = "ab"
RSET f(0) = "ab"
PRINT "["; f(1); "]["; f(0); "]"
PRINT "expressions"
t = "xy"
s = "12345678"
LSET s = t + "z" + LEFT$(s, 2)
PRINT "["; s; "]"
RSET s = s
PRINT "["; s; "]"
RSET s = LTRIM$(STR$(42))
PRINT "["; s; "]"
LSET s = STRING$(3, "*")
PRINT "["; s; "]"
Lset s = "lower"
rset s = "mixed"
PRINT "["; s; "]"
SYSTEM
