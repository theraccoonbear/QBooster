' Console INPUT: the prompt forms (;, comma, none, INPUT ;), several targets of each type, quoted strings, too few fields; the line is not echoed and no newline is written
' requires: console-input
$CONSOLE:ONLY
'< 12
'< 3,4
'< hello world
'< a,b
'< 5
'< "q,1",x
'<
'< 7, 8
'< 2.5
'< x y,9
'< 1,2
'< 1,2,3
'< 4,hello
'< "a"b,c
'< x"y
'< "unclosed
DIM a AS LONG, b AS LONG, s AS STRING, t AS STRING, d AS DOUBLE
INPUT a
PRINT "a="; a
INPUT "two"; a, b
PRINT "a="; a; "b="; b
INPUT "text", s
PRINT "s=["; s; "]"
INPUT "pair"; s, t
PRINT "s=["; s; "] t=["; t; "]"
INPUT ; a
PRINT "a="; a
INPUT "quoted"; s, t
PRINT "s=["; s; "] t=["; t; "]"
INPUT "empty"; s
PRINT "s=["; s; "]"
INPUT ; "semi"; a, b
PRINT "a="; a; "b="; b
INPUT "mix", d
PRINT "d="; d
INPUT "mixed"; s, a
PRINT "s=["; s; "] a="; a
INPUT "short"; a, b, d
PRINT "a="; a; "b="; b; "d="; d
INPUT "extra commas"; a, b
PRINT "a="; a; "b="; b
INPUT "x"; a, s
PRINT "a="; a; "s=["; s; "]"
INPUT "closed quote"; s, t
PRINT "s=["; s; "] t=["; t; "]"
INPUT "inner quote"; s
PRINT "s=["; s; "]"
INPUT "unclosed"; s
PRINT "s=["; s; "]"
SYSTEM
