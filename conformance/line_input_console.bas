' Console LINE INPUT: no question mark in any form, the whole line (commas, quotes, spaces) goes to the string; STRING * n, array and TYPE targets; keys as for INPUT; a prompt of the "," or ";" form is written as it is
' requires: console-input
$CONSOLE:ONLY
'< plain text
'< "quoted", with, commas
'<
'< semi
'< comma
'< no newline
'< both forms
'< 1,2
'< fixed-too-long
'< elem
'< field
'<x 61 09 62 08 63 0d
'<x 20 20 78 20 20 0d
DIM a AS STRING, f AS STRING * 6, arr(2) AS STRING
TYPE t
    s AS STRING
    n AS STRING * 3
END TYPE
DIM r AS t, i AS LONG
LINE INPUT a
PRINT "["; a; "]"
LINE INPUT a
PRINT "["; a; "]"
LINE INPUT a
PRINT "["; a; "]"
LINE INPUT "p1"; a
PRINT "["; a; "]"
LINE INPUT "p2", a
PRINT "["; a; "]"
LINE INPUT ; a
PRINT "["; a; "]"
LINE INPUT ; "p3"; a
PRINT "["; a; "]"
LINE INPUT a
PRINT "["; a; "]"
LINE INPUT f
PRINT "["; f; "]"
i = 2
LINE INPUT arr(i)
PRINT "["; arr(i); "]"
LINE INPUT r.s
PRINT "["; r.s; "]"
LINE INPUT a
PRINT "["; a; "]"
LINE INPUT a
PRINT "["; a; "]"; LEN(a)
SYSTEM
