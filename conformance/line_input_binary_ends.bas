' LINE INPUT # on BINARY files with every line ending (CRLF, LF, CR, none), 0 to 3 bytes after it, empty lines, an empty file and lines around libqb's 512-byte buffer (file_line_input_string_binary)
$CONSOLE:ONLY
ON ERROR GOTO bad
DIM t$(40)
n = 0
n = n + 1: t$(n) = ""
n = n + 1: t$(n) = "ab" + CHR$(13) + CHR$(10)
n = n + 1: t$(n) = "ab" + CHR$(10)
n = n + 1: t$(n) = "ab" + CHR$(13)
n = n + 1: t$(n) = "ab"
n = n + 1: t$(n) = "ab" + CHR$(13) + CHR$(10) + "c"
n = n + 1: t$(n) = "ab" + CHR$(13) + CHR$(10) + "cd"
n = n + 1: t$(n) = "ab" + CHR$(13) + CHR$(10) + "cde"
n = n + 1: t$(n) = "ab" + CHR$(10) + "c"
n = n + 1: t$(n) = "ab" + CHR$(10) + "cd"
n = n + 1: t$(n) = "ab" + CHR$(10) + "cde"
n = n + 1: t$(n) = "ab" + CHR$(13) + "c"
n = n + 1: t$(n) = "ab" + CHR$(13) + "cde"
n = n + 1: t$(n) = "ab" + CHR$(13) + CHR$(10) + CHR$(13) + CHR$(10)
n = n + 1: t$(n) = "ab" + CHR$(13) + CHR$(10) + "c" + CHR$(13) + CHR$(10) + "d"
n = n + 1: t$(n) = CHR$(10) + "abcd"
n = n + 1: t$(n) = CHR$(10)
n = n + 1: t$(n) = CHR$(13) + CHR$(10) + "abcd"
n = n + 1: t$(n) = "ab" + CHR$(10) + CHR$(10) + "cdef"
n = n + 1: t$(n) = STRING$(512, "x")
n = n + 1: t$(n) = STRING$(513, "x")
n = n + 1: t$(n) = STRING$(512, "x") + CHR$(10)
n = n + 1: t$(n) = STRING$(1025, "x")
n = n + 1: t$(n) = STRING$(600, "x") + CHR$(10) + "abcdef"
n = n + 1: t$(n) = STRING$(511, "x") + CHR$(13) + CHR$(10)
n = n + 1: t$(n) = STRING$(512, "x") + CHR$(13)
n = n + 1: t$(n) = STRING$(511, "x") + CHR$(10) + "abcdef"
FOR i = 1 TO n
    _WRITEFILE "lbe.dat", t$(i)
    OPEN "lbe.dat" FOR BINARY AS #1
    PRINT "case"; i; LOF(1)
    FOR k = 1 TO 5
        c$ = "?"
        LINE INPUT #1, c$
        l = LEN(c$): IF l > 8 THEN c$ = LEFT$(c$, 3) + "..." + RIGHT$(c$, 2)
        r$ = "": FOR j = 1 TO LEN(c$): r$ = r$ + LTRIM$(STR$(ASC(c$, j))) + ",": NEXT
        PRINT " "; l; r$; LOC(1); SEEK(1); EOF(1)
        IF EOF(1) THEN EXIT FOR
    NEXT
    LINE INPUT #1, c$
    PRINT " after:"; LOC(1); EOF(1)
    CLOSE #1
NEXT
KILL "lbe.dat"
PRINT "end"
SYSTEM
bad:
PRINT " ->"; ERR
RESUME NEXT
