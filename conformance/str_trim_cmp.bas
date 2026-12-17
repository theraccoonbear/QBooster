' _TRIM$ (spaces only, both ends), _STRCMP (bytes, then length) and _STRICMP (A-Z as a-z, then length): empty strings, prefixes, bytes above 127, letters against the characters between Z and a
$CONSOLE:ONLY
DIM s AS STRING, t AS STRING
s = "   ab c   "
PRINT "["; _TRIM$(s); "]["; _TRIM$(""); "]["; _TRIM$("     "); "]["; _TRIM$("x"); "]"
PRINT "["; _TRIM$(CHR$(9) + " a " + CHR$(9)); "]["; _TRIM$(" " + CHR$(0) + " "); "]"; LEN(_TRIM$(" " + CHR$(0) + " "))
PRINT "["; _TRIM$(s + "z"); "]["; _TRIM$("q" + s); "]"
PRINT _STRCMP("", ""); _STRCMP("", "a"); _STRCMP("a", ""); _STRCMP("abc", "abc")
PRINT _STRCMP("abc", "abd"); _STRCMP("abd", "abc"); _STRCMP("ab", "abc"); _STRCMP("abc", "ab")
PRINT _STRCMP("a", "B"); _STRCMP("A", "b"); _STRCMP("Abc", "abc"); _STRCMP(CHR$(200), CHR$(100))
PRINT _STRCMP("a" + CHR$(0), "a"); _STRCMP("zz", "zzz")
PRINT _STRICMP("", ""); _STRICMP("", "a"); _STRICMP("a", ""); _STRICMP("ABC", "abc")
PRINT _STRICMP("abc", "ABD"); _STRICMP("ABD", "abc"); _STRICMP("Ab", "aBc"); _STRICMP("aBC", "Ab")
PRINT _STRICMP("[", "a"); _STRICMP("[", "A"); _STRICMP("_", "Z"); _STRICMP("_", "z"); _STRICMP("@", "`")
PRINT _STRICMP(CHR$(196), CHR$(228)); _STRICMP(CHR$(200), "a")
s = "Hello": t = "hello"
PRINT _STRCMP(s, t); _STRICMP(s, t); _STRCMP(t, s + "!"); _STRICMP(s + "!", t)
PRINT _STRCMP(LEFT$(s, 2), MID$(t, 1, 2)) + 10
SYSTEM
