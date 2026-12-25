' Names that are not file names keep their backslashes: ENVIRON values, an environment variable name, strings printed and measured (libqb converts only the file name arguments)
' requires: posix-paths
$CONSOLE:ONLY
DIM s AS STRING
s = "a\b\\c\"
ENVIRON "PBN_VAR=" + s
PRINT "["; ENVIRON$("PBN_VAR"); "]"; LEN(ENVIRON$("PBN_VAR"))
PRINT "["; s; "]"; LEN(s); INSTR(s, "\"); INSTR(s, "/")
OPEN "pbn_lit.tmp" FOR OUTPUT AS #1
PRINT #1, s
CLOSE #1
PRINT "["; _READFILE$("pbn_lit.tmp"); "]"
KILL "pbn_lit.tmp"
SYSTEM
