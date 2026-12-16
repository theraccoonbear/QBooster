' Short strings made and released many times (MID$, MKS$, CHR$, SUB locals, FUNCTION results) keep their own contents, around 64 bytes and when a short value grows
$CONSOLE:ONLY
DECLARE SUB addhash (v AS SINGLE)
DECLARE FUNCTION pad$ (n AS INTEGER)
DIM SHARED h AS _UNSIGNED LONG
DIM i AS INTEGER, j AS INTEGER, s AS STRING, t AS STRING, u AS STRING

FOR i = 1 TO 2000
    addhash i / 7
NEXT
PRINT "hash:"; h

s = ""
FOR i = 1 TO 200
    t = MID$("abcdefghij", (i MOD 10) + 1, 1)
    IF ASC(MID$(t, 1, 1)) > 100 THEN s = s + UCASE$(t) ELSE s = s + t
NEXT
PRINT LEN(s); LEFT$(s, 30); RIGHT$(s, 10)

FOR j = 60 TO 68
    t = pad$(j)
    u = t + CHR$(65 + j - 60)
    PRINT j; LEN(t); LEN(u); RIGHT$(u, 3)
NEXT

t = "x"
FOR j = 1 TO 8
    t = t + t
    u = MID$(t, 2, 1) + STRING$(j, "y")
    PRINT LEN(t); u
NEXT
t = LEFT$(t, 3)
PRINT t; LEN(t)
SYSTEM

SUB addhash (v AS SINGLE)
    DIM b AS STRING, k AS INTEGER
    b = MKS$(v)
    FOR k = 1 TO 4
        h = ((h XOR ASC(MID$(b, k, 1))) * 16777619) AND &HFFFFFFFF
    NEXT
END SUB

FUNCTION pad$ (n AS INTEGER)
    DIM r AS STRING
    r = STRING$(n, "-") + "|"
    pad$ = r
END FUNCTION
