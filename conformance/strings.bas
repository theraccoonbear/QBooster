' String variables, concatenation, STR$, LEN, comparison
$CONSOLE:ONLY
DIM s AS STRING, t AS STRING, n AS INTEGER
s = "hello"
t = s + ", " + "world"
PRINT t; LEN(t); LEN(s); LEN("")
PRINT "[" + STR$(42) + "]"; "["; STR$(-42); "]"; "["; STR$(0); "]"
PRINT STR$(1.5) + STR$(-1.5) + STR$(1# / 3)
n = 12: s = "n" + STR$(n): PRINT s
u$ = "suffix": PRINT u$; LEN(u$)
s = s + s: PRINT s
PRINT "abc" < "abd"; "abc" = "abc"; "b" > "abc"; "" < "a"; "A" < "a"; "ab" <> "ab"
PRINT LEN(n); LEN(s)
s = "": PRINT "["; s; "]"
SYSTEM
