' STRING * n elements of a TYPE: NULs at the start, assignment truncates or pads, CONST length, array elements, nested TYPEs, arrays of the TYPE, whole-value copies, comparison, a TYPE parameter, elements passed to a SUB (also in parentheses), MID$ on an element, an element subscript out of range
$CONSOLE:ONLY
CONST NL = 6
TYPE Tag
    k AS STRING * 2
    v AS INTEGER
END TYPE
TYPE Item
    nm AS STRING * NL
    code AS STRING * 3
    parts(1 TO 3) AS STRING * 2
    t AS Tag
    note AS STRING
END TYPE
TYPE Plain
    a AS STRING * 4
    b AS LONG
END TYPE
DIM x AS Item, y AS Item, items(1 TO 2) AS Item, p AS Plain, q AS Plain
ON ERROR GOTO bad

PRINT LEN(x.nm); LEN(x.code); ASC(x.nm); ASC(x.parts(2), 2); ASC(x.t.k); x.code = STRING$(3, 0)
x.nm = "Widget-long": x.code = "A": x.parts(1) = "abc": x.parts(3) = "z": x.t.k = "kv": x.t.v = 7: x.note = "n"
PRINT "["; x.nm; "]["; x.code; "]["; x.parts(1); "]["; x.parts(3); "]["; x.t.k; "]"; x.t.v; x.note
PRINT x.code = "A"; x.code = "A  "; x.nm > x.code; LEN(x.nm + x.code)

PRINT "copy"
y = x
y.nm = "other": y.parts(1) = "Y"
PRINT "["; x.nm; "]["; y.nm; "]["; x.parts(1); "]["; y.parts(1); "]["; y.code; "]["; y.t.k; "]"
p.a = "abcdef": p.b = 3
q = p
p.a = "w"
PRINT "["; p.a; "]["; q.a; "]"; q.b

PRINT "arrays"
items(2).nm = "second": items(2).parts(2) = "pp"
items(1) = items(2)
items(2).code = "xyz"
PRINT "["; items(1).nm; "]["; items(1).parts(2); "]["; items(2).code; "]"; ASC(items(1).code)

PRINT "MID$"
MID$(x.nm, 3) = "**"
MID$(x.parts(3), 2, 1) = "!"
PRINT "["; x.nm; "]["; x.parts(3); "]"

PRINT "SUB"
Rename x
PRINT "["; x.nm; "]["; x.code; "]"
Grow x.code
PRINT "["; x.code; "]"
Grow (x.nm)
PRINT "["; x.nm; "]"
Grow items(2).parts(1)
PRINT "["; items(2).parts(1); "]"

PRINT "out of range"
x.parts(4) = "oo"
PRINT "["; x.parts(1); "]"
PRINT "END"
SYSTEM

bad:
PRINT "error"; ERR
RESUME NEXT

SUB Rename (it AS Item)
    it.nm = "renamed"
    it.code = it.code + "BC"
END SUB

SUB Grow (s AS STRING)
    s = s + "++"
    PRINT "in ["; s; "]"; LEN(s)
END SUB
