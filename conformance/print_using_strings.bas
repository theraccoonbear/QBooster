' PRINT USING string fields: ! (first character), & (whole string), \ \ of every width from 2, padding of short and empty strings, a NUL inside the text, an unclosed \ as literal text
$CONSOLE:ONLY
a$ = "hello"
PRINT USING "[!]"; a$
PRINT USING "[!]"; ""
PRINT USING "[&]"; a$
PRINT USING "[&]"; ""
PRINT USING "[\\]"; a$
PRINT USING "[\ \]"; a$
PRINT USING "[\  \]"; a$
PRINT USING "[\   \]"; a$
PRINT USING "[\    \]"; a$
PRINT USING "[\     \]"; a$
PRINT USING "[\      \]"; a$
PRINT USING "[\  \]"; "ab"
PRINT USING "[\  \]"; ""
PRINT USING "[!][&][\ \]"; "xyz"; "pq"; "mnop"
PRINT USING "[&]"; "ab" + CHR$(0) + "cd"
PRINT USING "[\ ][&]"; "q"
PRINT USING "[\x\][&]"; "q"
PRINT USING "&"; "only"
PRINT USING "!"; "only"
PRINT USING "\  \"; "only one"
PRINT USING "[!][##]"; "z"; 5
PRINT USING "[##][&]"; 5; "z"
SYSTEM
