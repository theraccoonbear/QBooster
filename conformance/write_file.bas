' WRITE #: field formatting for every type, strings with commas and quotes, empty items, CRLF line ends
$CONSOLE:ONLY
DIM f AS INTEGER, ln AS STRING, n AS INTEGER
DIM i%, l&, q&&, s!, d#, x##, t$
i% = -12: l& = 70000: q&& = 9000000000&&: s! = 1.5: d# = -2.25: x## = 3.5: t$ = "a,b"
f = FREEFILE
OPEN "write_file.tmp" FOR OUTPUT AS #f
WRITE #f, i%, l&, q&&, s!, d#, x##, t$
WRITE #f, "hello"
WRITE #f, 42
WRITE #f, "say " + CHR$(34) + "hi" + CHR$(34)
WRITE #f, "", "x", ""
WRITE #f,
WRITE #f, 0, -0.5, 100000000, 1E10, 1.5E-5, .1
WRITE #f, 3 + 4, "ab" + "cd", i% * 2, LEN(t$)
WRITE #f, 123456789.123, 1D+20, 16777217, 1E38
WRITE #f, " padded ", "  "
WRITE #f, 1 / 3, 2 / 3!, -1 / 7#
CLOSE #f
f = FREEFILE
OPEN "write_file.tmp" FOR INPUT AS #f
DO WHILE NOT EOF(f)
    LINE INPUT #f, ln
    n = n + 1
    PRINT n; ":"; ln; "|"; LEN(ln)
LOOP
CLOSE #f
PRINT LEN(_READFILE$("write_file.tmp"))
f = FREEFILE
OPEN "write_file.tmp" FOR APPEND AS #f
WRITE #f, "more", 1
CLOSE #f
PRINT LEN(_READFILE$("write_file.tmp"))
KILL "write_file.tmp"
SYSTEM
