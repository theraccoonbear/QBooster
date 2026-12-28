' INSTR and _INSTRREV: every start and length form, bytes 0 and 255, partial matches that overlap, matches at both ends, then every short string over three bytes
$CONSOLE:ONLY
ON ERROR GOTO bad
DIM s AS STRING, f AS STRING, z AS STRING, h AS STRING
DIM i AS LONG, j AS LONG, k AS LONG, n AS LONG, r AS LONG, sum1 AS LONG, sum2 AS LONG, sum3 AS LONG, sum4 AS LONG
s = "abcabcabd"
PRINT "absent"; INSTR(s, "x"); INSTR(s, CHR$(13)); INSTR(4, s, "x"); INSTR(s, "xy"); INSTR(s, "ax"); INSTR(s, "dx"); INSTR(9, s, "a")
PRINT "one byte"; INSTR(s, "a"); INSTR(s, "d"); INSTR(2, s, "a"); INSTR(9, s, "d"); INSTR(10, s, "d"); INSTR(8, s, "b"); INSTR(9, s, "b")
PRINT "no start"; INSTR(s, "abd"); INSTR(s, "cab"); INSTR(s, s); INSTR(s, "bd")
PRINT "start"; INSTR(1, s, "abc"); INSTR(2, s, "abc"); INSTR(4, s, "abc"); INSTR(5, s, "abc"); INSTR(7, s, "abd"); INSTR(8, s, "abd")
PRINT "start below 1"; INSTR(0, s, "b"); INSTR(-7, s, "abd"); INSTR(0, s, ""); INSTR(-1, s, ""); INSTR(0, "", ""); INSTR(-2147483648, s, "c")
PRINT "start at and past the end"; INSTR(9, s, ""); INSTR(10, s, ""); INSTR(10, s, "a"); INSTR(100, s, "a"); INSTR(2147483647, s, "a"); INSTR(2147483647, s, "ab"); INSTR(2147483647, s, "")
PRINT "empty needle"; INSTR(s, ""); INSTR(3, s, ""); INSTR("", ""); INSTR(1, "", "")
PRINT "empty haystack"; INSTR("", "a"); INSTR(1, "", "a"); INSTR(0, "", "a"); INSTR(5, "", "")
PRINT "needle longer"; INSTR("ab", "abc"); INSTR(1, "a", "aa"); INSTR(2, "abc", "bcd"); INSTR(s, s + "a")
z = "a" + CHR$(0) + "b" + CHR$(0) + CHR$(0) + "c" + CHR$(255) + CHR$(254) + CHR$(255) + CHR$(255) + CHR$(127) + CHR$(128)
PRINT "bytes 0 and 255"; INSTR(z, CHR$(0)); INSTR(3, z, CHR$(0)); INSTR(z, CHR$(0) + CHR$(0)); INSTR(z, CHR$(0) + "c"); INSTR(z, CHR$(255));
PRINT INSTR(8, z, CHR$(255)); INSTR(z, CHR$(255) + CHR$(255)); INSTR(z, CHR$(254) + CHR$(255)); INSTR(z, CHR$(128)); INSTR(z, CHR$(127) + CHR$(0)); INSTR(z, CHR$(0) + CHR$(255))
PRINT "overlapping"; INSTR("aaaaaab", "aaab"); INSTR("aaaaaa", "aaab"); INSTR("abababac", "abac"); INSTR("aabaabaaab", "aabaaab"); INSTR(2, "aaaa", "aaa"); INSTR(3, "aaaa", "aaa"); INSTR("aaaaaab", "ab")
h = STRING$(5000, "a") + "b" + STRING$(5000, "c")
PRINT "long"; INSTR(h, "b"); INSTR(h, "ab"); INSTR(h, "bc"); INSTR(h, "ac"); INSTR(5002, h, "b"); INSTR(h, "cb"); INSTR(h, STRING$(4000, "a") + "b"); INSTR(h, STRING$(5000, "c")); INSTR(h, STRING$(5001, "c"))
PRINT "rev absent"; _INSTRREV(s, "x"); _INSTRREV(5, s, "x"); _INSTRREV(s, "xy"); _INSTRREV(2, s, "c")
PRINT "rev no start"; _INSTRREV(s, "a"); _INSTRREV(s, "abc"); _INSTRREV(s, "d"); _INSTRREV(s, s); _INSTRREV(s, "")
PRINT "rev start"; _INSTRREV(7, s, "a"); _INSTRREV(6, s, "a"); _INSTRREV(4, s, "abc"); _INSTRREV(3, s, "abc"); _INSTRREV(9, s, "abd"); _INSTRREV(3, s, "")
PRINT "rev start out of range"; _INSTRREV(0, s, "a"); _INSTRREV(-5, s, "abc"); _INSTRREV(10, s, "a"); _INSTRREV(2147483647, s, "abc"); _INSTRREV(0, s, ""); _INSTRREV(100, s, "")
PRINT "rev empty and longer"; _INSTRREV("", "a"); _INSTRREV("", ""); _INSTRREV(1, "", ""); _INSTRREV("ab", "abc"); _INSTRREV(1, "ab", "abc")
PRINT "rev bytes 0 and 255"; _INSTRREV(z, CHR$(0)); _INSTRREV(4, z, CHR$(0)); _INSTRREV(z, CHR$(0) + CHR$(0)); _INSTRREV(z, CHR$(255)); _INSTRREV(9, z, CHR$(255)); _INSTRREV(z, CHR$(255) + CHR$(255))
PRINT "rev overlapping"; _INSTRREV("aaaaaa", "aaa"); _INSTRREV(3, "aaaaaa", "aaa"); _INSTRREV("abababa", "aba"); _INSTRREV(4, "abababa", "aba")
PRINT "rev long"; _INSTRREV(h, "a"); _INSTRREV(h, "b"); _INSTRREV(h, "cc"); _INSTRREV(4000, h, "aa")
' the needle after a stretch without its first byte, of every length from 0 to 40
FOR i = 0 TO 40
    s = STRING$(i, "x") + "ab" + STRING$(i, "x")
    PRINT "after"; i; INSTR(s, "a"); INSTR(s, "ab"); INSTR(s, "b"); INSTR(i + 1, s, "ab"); INSTR(i + 2, s, "ab"); INSTR(s, "aa"); _INSTRREV(s, "ab")
NEXT
' every haystack of 0 to 5 bytes and needle of 0 to 3 bytes over CHR$(0), "a" and CHR$(255), with no start and with -1 to 7
FOR i = 0 TO 363
    s = word$(i)
    FOR j = 0 TO 39
        f = word$(j)
        n = n + 1
        sum1 = (sum1 * 7 + INSTR(s, f)) MOD 1000003
        sum2 = (sum2 * 7 + _INSTRREV(s, f)) MOD 1000003
        FOR k = -1 TO 7
            r = INSTR(k, s, f)
            sum3 = (sum3 * 7 + r) MOD 1000003
            r = _INSTRREV(k, s, f)
            sum4 = (sum4 * 7 + r + 1) MOD 1000003
        NEXT
    NEXT
    IF i MOD 40 = 39 OR i = 363 THEN PRINT "to"; i; n; sum1; sum2; sum3; sum4
NEXT
SYSTEM
bad:
PRINT "error"; ERR
RESUME NEXT

' the k-th string over the three bytes: "" first, then those of one byte, of two, ...
FUNCTION word$ (k AS LONG)
    DIM v AS LONG, o AS STRING
    v = k
    DO WHILE v > 0
        v = v - 1
        o = MID$(CHR$(0) + "a" + CHR$(255), (v MOD 3) + 1, 1) + o
        v = v \ 3
    LOOP
    word$ = o
END FUNCTION
