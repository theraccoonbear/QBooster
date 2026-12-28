' NAME of a file with a slash after a name: error 5, and the file stays; a missing folder or file comes first; a folder may have the slash
' requires: posix-files
$CONSOLE:ONLY
DIM SHARED e AS INTEGER, s$
s$ = _STARTDIR$
IF RIGHT$(s$, 1) <> "/" THEN s$ = s$ + "/"
ON ERROR GOTO bad
MakeFile "ns_f"
PRINT "inside one folder"
Move "ns_f/", "ns_g"
Move "ns_f", "ns_g/"
Move "ns_f/", "ns_g/"
Move "ns_f//", "ns_g"
Move "ns_f/", "ns_f"
Move "ns_f/", "ns_none/g"
Move "ns_none/", "ns_g"
Move "ns_f/", ""
MKDIR "ns_d"
Move "ns_f", "ns_d/"
Move "ns_f/", "ns_d/g"
PRINT _FILEEXISTS("ns_f"); _FILEEXISTS("ns_g"); _FILEEXISTS("ns_d/g")
Move "ns_d/", "ns_e"
Move "ns_e", "ns_d/"
PRINT _DIREXISTS("ns_d"); _DIREXISTS("ns_e")
PRINT "to another folder"
Move "ns_f/", s$ + "ns_h"
Move "ns_f", s$ + "ns_h/"
Move "ns_f/", s$ + "ns_none/h"
PRINT _FILEEXISTS("ns_f"); _FILEEXISTS(s$ + "ns_h")
Move "ns_d/", s$ + "ns_i/"
PRINT _DIREXISTS("ns_d"); _DIREXISTS(s$ + "ns_i")
Move "ns_f", s$ + "ns_h"
PRINT _FILEEXISTS("ns_f"); _FILEEXISTS(s$ + "ns_h")
KILL s$ + "ns_h"
RMDIR s$ + "ns_i"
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
