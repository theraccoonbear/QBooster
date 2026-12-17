' Probes LEN of STRING * n TYPE elements (always n, whatever is stored) and of TYPEs and arrays of TYPEs holding them
$CONSOLE:ONLY
CONST W = 6
TYPE Person
    first AS STRING * 10
    one AS STRING * 1
    wide AS STRING * W
    n AS INTEGER
    codes(1 TO 3) AS STRING * 2
END TYPE
DIM p AS Person, ps(4) AS Person
PRINT LEN(p.first); LEN(p.one); LEN(p.wide); LEN(p.codes(2))
p.first = "Al": p.one = "xyz": p.wide = "abcdefghij"
PRINT LEN(p.first); LEN(p.one); LEN(p.wide); LEN(RTRIM$(p.first)); LEN(p.first + "!")
PRINT LEN(p); LEN(ps(3)); LEN(ps(1).wide); LEN(ps(2).codes(3))
SYSTEM
