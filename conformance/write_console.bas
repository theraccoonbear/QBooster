' WRITE to the console: quoted strings, numbers without padding, commas, no spaces, a newline at the end
$CONSOLE:ONLY
DIM i%, l&, q&&, s!, d#, x##, t$
i% = -12: l& = 70000: q&& = 9000000000&&: s! = 1.5: d# = -2.25: x## = 3.5: t$ = "a,b"
WRITE i%, l&, q&&, s!, d#, x##, t$
WRITE "hello"
WRITE 42
WRITE "say " + CHR$(34) + "hi" + CHR$(34)
WRITE "", "x", ""
WRITE
WRITE 0, -0.5, 100000000, 1E10, 1.5E-5, .1
WRITE 3 + 4, "ab" + "cd", i% * 2, LEN(t$)
WRITE 1 / 3, 2 / 3!, -1 / 7#
PRINT "after"
SYSTEM
