' String comparison: = <> < > <= >= on equal strings, prefixes, empty strings, case and high bytes
$CONSOLE:ONLY
Cmp "abc", "abc"
Cmp "abc", "abd"
Cmp "ab", "abc"
Cmp "abc", "ab"
Cmp "", ""
Cmp "", "a"
Cmp "a", "B"
Cmp "Z", "a"
Cmp CHR$(200), "z"
Cmp "a" + CHR$(0), "a"
Cmp " a", "a"
SYSTEM

SUB Cmp (x AS STRING, y AS STRING)
    PRINT "["; x; "] ["; y; "]"; x = y; x <> y; x < y; x > y; x <= y; x >= y
END SUB
