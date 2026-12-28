' NAME of a file with a slash after the new name, or after the old one where the new name is no good either: which error comes first
' requires: posix-files rename-slash
$CONSOLE:ONLY
DIM SHARED e AS INTEGER, s$
s$ = _STARTDIR$
IF RIGHT$(s$, 1) <> "/" THEN s$ = s$ + "/"
ON ERROR GOTO bad
MakeFile "ns_f"
Move "ns_f", "ns_g/"
Move "ns_f/", "ns_none/g"
Move "ns_f/", ""
Move "ns_f", s$ + "ns_h/"
Move "ns_f/", s$ + "ns_none/h"
PRINT _FILEEXISTS("ns_f"); _FILEEXISTS("ns_g"); _FILEEXISTS(s$ + "ns_h")
KILL "ns_f"
SYSTEM
bad:
e = ERR
RESUME NEXT

SUB Move (from$, to$)
    e = 0: NAME from$ AS to$
    PRINT "error"; e
END SUB

SUB MakeFile (f$)
    OPEN f$ FOR OUTPUT AS #1
    PRINT #1, "text"
    CLOSE #1
END SUB
