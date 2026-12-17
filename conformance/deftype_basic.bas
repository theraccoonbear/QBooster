' DEFINT, DEFLNG, DEFSNG, DEFDBL and DEFSTR: letters, ranges, lists; suffix and AS override; source order
$CONSOLE:ONLY
' before any DEF statement: SINGLE
a = 2.5: PRINT a
DEFINT A-C
a = 2.5: PRINT a, a!, a%
b = 40000: PRINT b
c% = 7: PRINT c
c! = 1.5: PRINT c!, c
DEFLNG D, F-G, X
d = 70000.5: f = 70001.5: g = -70000: x = 2 ^ 20
PRINT d; f; g; x
e = 1.25: PRINT e
DEFSNG H
h = 1 / 3: PRINT h
DEFDBL I-J
i = 1 / 3: j = 2 / 7: PRINT i; j
DEFSTR K
k = "text": PRINT k; LEN(k)
' a range written backwards covers the same letters
DEFLNG Q-M
m = 1.5: n = 2.5: q = 3.5: PRINT m; n; q
' lower case letters and blanks around the dash
defint r - s
r = 2.5: s = 3.5: PRINT r; s
' several ranges in one statement
DEFDBL T-U, W, Y-Z
t = 0.1: u = 0.2: w = 0.3: y = 0.4: z = 0.5: PRINT t + u + w + y + z
' AS keeps its type; the suffix of that type names the same variable
DEFINT V
DIM v AS DOUBLE
v = 1.5: PRINT v, v#
' a DEF after the name was used: from here on the name has the new type
p = 1.5: PRINT p
DEFINT P
p = 7.5: PRINT p, p!, p%
DEFSNG P
PRINT p, p%
' CONST takes the type of its value
DEFSTR L
CONST l = 5
PRINT l + 1
DEFINT O
CONST o = 2.5
PRINT o
SYSTEM
