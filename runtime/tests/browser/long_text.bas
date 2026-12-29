' browser: much console output, by its arguments: rows N, line N (UTF-8 without a line end), wide N, near N M (N lines of nearly 80 characters, then M parts of an unfinished one), endless, endline (docs/adr/1842-*.md)
$CONSOLE:ONLY
DIM x AS STRING, n AS LONG, i AS LONG
n = VAL(COMMAND$(2))
SELECT CASE COMMAND$(1)
    CASE "rows"
        FOR i = 1 TO n: PRINT "row"; i: NEXT
        DO UNTIL _FILEEXISTS("/tmp/go"): _LIMIT 100: LOOP
        FOR i = n + 1 TO n + 6000: PRINT "row"; i: NEXT
        PRINT "rows printed"
        DO UNTIL _FILEEXISTS("/tmp/ask"): _LIMIT 100: LOOP
    CASE "line"
        ' 1, 2, 3 and 4 bytes
        x = "a" + CHR$(195) + CHR$(164) + CHR$(226) + CHR$(130) + CHR$(172) + CHR$(240) + CHR$(159) + CHR$(152) + CHR$(128)
        FOR i = 1 TO n: PRINT x;: NEXT
        PRINT
    CASE "wide"
        x = STRING$(999, "x")
        FOR i = 1 TO n: PRINT x: NEXT
    CASE "near"
        FOR i = 1 TO n: PRINT "w"; i; STRING$(72, "x"): NEXT
        FOR i = 1 TO VAL(COMMAND$(3)): PRINT STRING$(100, "y");: NEXT
    CASE "endless"
        DO: i = i + 1: PRINT "row"; i: LOOP
    CASE "endline"
        DO: PRINT "x";: LOOP
END SELECT
LINE INPUT "done: ", x
PRINT "["; x; "]"
SYSTEM
