' legacy OPEN with a mode that is a variable or a longer string: only the first character counts
$CONSOLE:ONLY
DIM m AS STRING, f AS STRING
f = "olm.txt"
m = "Output"
OPEN m, #1, f
PRINT #1, "x"
CLOSE #1
m = "append"
OPEN m, #1, f
PRINT #1, "y"
CLOSE #1
m = "Input file"
OPEN m, #1, f
LINE INPUT #1, a$: PRINT "["; a$; "]"
LINE INPUT #1, a$: PRINT "["; a$; "]"
CLOSE #1
OPEN LEFT$("OUT", 1), #1, f
PRINT LOF(1)
CLOSE #1
KILL f
SYSTEM
