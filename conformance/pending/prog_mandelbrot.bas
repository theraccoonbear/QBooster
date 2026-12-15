' Program: ASCII Mandelbrot set rendered with escape-time iteration in DOUBLE
' Pending: waits on #3 (CONST) and #6 (arrays)
$CONSOLE:ONLY
CONST W = 64, H = 24, MAXIT = 60
DIM shades AS STRING
shades = " .:-=+*#%@"
DIM px AS INTEGER, py AS INTEGER, it AS INTEGER
DIM cr AS DOUBLE, ci AS DOUBLE, zr AS DOUBLE, zi AS DOUBLE, t AS DOUBLE
DIM ln AS STRING, inside AS LONG, total AS LONG
DIM hist(0 TO 9) AS LONG

FOR py = 0 TO H - 1
    ln = ""
    FOR px = 0 TO W - 1
        cr = -2.2 + px * 3.2 / W
        ci = -1.2 + py * 2.4 / H
        zr = 0: zi = 0
        it = 0
        DO WHILE it < MAXIT AND zr * zr + zi * zi <= 4
            t = zr * zr - zi * zi + cr
            zi = 2 * zr * zi + ci
            zr = t
            it = it + 1
        LOOP
        total = total + it
        IF it = MAXIT THEN
            inside = inside + 1
            ln = ln + "@"
        ELSE
            ln = ln + MID$(shades, 1 + (it MOD 9), 1)
        END IF
        hist(it MOD 10) = hist(it MOD 10) + 1
    NEXT px
    PRINT ln
NEXT py
PRINT "inside ="; inside
PRINT "total iterations ="; total
PRINT "mean ="; total / (W * H)
FOR it = 0 TO 9
    PRINT it; hist(it)
NEXT it
SYSTEM
