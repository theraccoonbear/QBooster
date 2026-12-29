' STATIC name() AS a TYPE is the SHARED array of that name even if that one has another TYPE, and the elements are those of its own TYPE
$CONSOLE:ONLY
DEFLNG A-Z
TYPE t
    n AS LONG
    s AS STRING
END TYPE
TYPE tt
    a AS LONG
    n AS LONG
    b AS DOUBLE
END TYPE
REDIM SHARED z(3) AS t, y(3) AS t
z(3).n = 3: z(3).s = "z": y(3).n = 4
CALL one: CALL one
PRINT UBOUND(z); z(1).n; z(3).n; z(3).s; UBOUND(y); y(3).n
SYSTEM
SUB one
    STATIC z() AS tt
    PRINT UBOUND(z); z(3).n; z(3).s;
    REDIM _PRESERVE z(9) AS t
    z(1).n = z(1).n + 7
    PRINT UBOUND(z); z(1).n; z(3).n; z(3).s
END SUB
