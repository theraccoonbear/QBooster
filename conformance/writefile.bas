' _WRITEFILE writes a string's bytes as they are to a new or truncated file; errors for a path that cannot be written
$CONSOLE:ONLY
DIM s AS STRING, i AS LONG, b AS STRING
ON ERROR GOTO handler

s = "hello" + CHR$(0) + CHR$(255) + CHR$(13) + CHR$(10) + CHR$(26) + "end"
_WRITEFILE "wf_a.tmp", s
b = _READFILE$("wf_a.tmp")
PRINT LEN(b); b = s
FOR i = 1 TO LEN(b)
    PRINT ASC(b, i);
NEXT
PRINT

_WRITEFILE "wf_a.tmp", "ab"
b = _READFILE$("wf_a.tmp")
PRINT LEN(b); b

_WRITEFILE "wf_a.tmp", ""
PRINT LEN(_READFILE$("wf_a.tmp")); _FILEEXISTS("wf_a.tmp")

s = STRING$(70000, "z")
_WRITEFILE "wf_a.tmp", s + "!"
b = _READFILE$("wf_a.tmp")
PRINT LEN(b); RIGHT$(b, 2)
KILL "wf_a.tmp"

_WRITEFILE "wf_missing.tmp/x.tmp", "x"
PRINT _FILEEXISTS("wf_missing.tmp/x.tmp")
_WRITEFILE "", "x"
MKDIR "wf_dir.tmp"
_WRITEFILE "wf_dir.tmp", "x"
PRINT _DIREXISTS("wf_dir.tmp")
RMDIR "wf_dir.tmp"
_WRITEFILE "wf_b.tmp" + CHR$(0) + "tail", "nul"
PRINT _FILEEXISTS("wf_b.tmp")
KILL "wf_b.tmp"
PRINT "done"
SYSTEM

handler:
PRINT "error"; ERR
RESUME NEXT
