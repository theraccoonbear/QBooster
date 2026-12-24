' Console INPUT targets: array elements and TYPE elements of every kind, STRING * n (too long a text is cut by dropping keys), a _BIT variable is read but never stored, a subscript error ends the statement before any key is read, references are evaluated before the keys and every target is cleared first
' requires: console-input
$CONSOLE:ONLY
'< 11
'< 22,abc
'< 33,44
'< hello,world
'< 55,66,77
'< abcdef
'< ab,cde
'< 1
'< 8,9
'< 7
'< 5
'< 6
'< 4,5
'< 3,4
'< 9
'< x
TYPE rec
    n AS LONG
    s AS STRING
    f AS STRING * 4
    d AS DOUBLE
END TYPE
DIM a(1 TO 3) AS LONG, s(2) AS STRING, fx(2) AS STRING * 3, r AS rec, rs(1) AS rec
DIM fs AS STRING * 5, b AS _BIT, i AS LONG, j AS LONG, u(2) AS _UNSIGNED _BYTE, k AS SINGLE
ON ERROR GOTO h
INPUT a(2)
PRINT "a2="; a(2)
INPUT a(1), s(1)
PRINT "a1="; a(1); "s1=["; s(1); "]"
INPUT r.n, r.d
PRINT "r.n="; r.n; "r.d="; r.d
INPUT r.s, r.f
PRINT "r.s=["; r.s; "] r.f=["; r.f; "]"
i = 1
INPUT rs(i).n, rs(i).d, rs(i).s
PRINT "rs.n="; rs(1).n; "rs.d="; rs(1).d; "rs.s=["; rs(1).s; "]"
INPUT fs
PRINT "fs=["; fs; "]"
INPUT fx(1), fx(2)
PRINT "fx=["; fx(1); "]["; fx(2); "]"
b = 1
INPUT b
PRINT "b="; b
a(1) = 100: a(2) = 200: a(3) = 300
INPUT a(1), a(2)
PRINT a(1); a(2); a(3)
i = 3
INPUT i, a(i)
PRINT "i="; i; "a(3)="; a(3); "a(1)="; a(1)
a(1) = 100: a(2) = 200
INPUT a(1), a(1)
PRINT a(1); a(2)
INPUT a(9)
PRINT "after"; ERR
INPUT s(7), a(1)
PRINT "after"; ERR; a(1)
j = 2
INPUT u(j)
PRINT "u2="; u(j)
INPUT k
PRINT "k="; k
INPUT i
PRINT "i="; i
SYSTEM
h:
PRINT "|error"; ERR; "line"; _ERRORLINE
RESUME NEXT
