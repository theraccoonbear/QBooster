' Program: Conway's Life on a wrapping text grid for 20 generations, with population and checksum per generation
' Pending: waits on #3 (CONST) and #6 (2-D arrays)
$CONSOLE:ONLY
CONST W = 24, H = 12, GENS = 20
DIM cur(0 TO H - 1, 0 TO W - 1) AS INTEGER
DIM nxt(0 TO H - 1, 0 TO W - 1) AS INTEGER
DIM x AS INTEGER, y AS INTEGER, g AS INTEGER, n AS INTEGER, dx AS INTEGER, dy AS INTEGER
DIM pop AS INTEGER, chk AS LONG, ln AS STRING

' glider and a blinker and an r-pentomino
cur(1, 2) = 1: cur(2, 3) = 1: cur(3, 1) = 1: cur(3, 2) = 1: cur(3, 3) = 1
cur(8, 15) = 1: cur(8, 16) = 1: cur(8, 17) = 1
cur(5, 10) = 1: cur(5, 11) = 1: cur(6, 9) = 1: cur(6, 10) = 1: cur(7, 10) = 1

FOR g = 0 TO GENS
    pop = 0: chk = 0
    FOR y = 0 TO H - 1
        FOR x = 0 TO W - 1
            IF cur(y, x) THEN pop = pop + 1: chk = (chk * 7 + y * W + x) MOD 99991
        NEXT x
    NEXT y
    PRINT "gen"; g; "pop"; pop; "chk"; chk
    IF g = 0 OR g = 10 OR g = GENS THEN
        FOR y = 0 TO H - 1
            ln = ""
            FOR x = 0 TO W - 1
                IF cur(y, x) THEN ln = ln + "#" ELSE ln = ln + "."
            NEXT x
            PRINT ln
        NEXT y
    END IF
    FOR y = 0 TO H - 1
        FOR x = 0 TO W - 1
            n = 0
            FOR dy = -1 TO 1
                FOR dx = -1 TO 1
                    IF dx <> 0 OR dy <> 0 THEN
                        n = n + cur((y + dy + H) MOD H, (x + dx + W) MOD W)
                    END IF
                NEXT dx
            NEXT dy
            IF cur(y, x) THEN
                nxt(y, x) = (n = 2 OR n = 3) * -1
            ELSE
                nxt(y, x) = (n = 3) * -1
            END IF
        NEXT x
    NEXT y
    FOR y = 0 TO H - 1
        FOR x = 0 TO W - 1
            cur(y, x) = nxt(y, x)
        NEXT x
    NEXT y
NEXT g
SYSTEM
