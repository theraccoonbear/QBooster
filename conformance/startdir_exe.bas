' Relative paths resolve in the executable's directory; _STARTDIR$ is the directory the program was launched from
$CONSOLE:ONLY
DIM exe AS STRING, ed AS STRING, sd AS STRING, s AS STRING, i AS LONG, f AS INTEGER
exe = COMMAND$(0)
FOR i = 1 TO LEN(exe)
    IF MID$(exe, i, 1) = "/" THEN ed = LEFT$(exe, i)
NEXT
sd = _STARTDIR$
PRINT LEN(ed) > 1; RIGHT$(sd, 1) = "/"

f = FREEFILE
OPEN "startdir_rel.tmp" FOR OUTPUT AS #f
PRINT #f, "relative"
CLOSE #f
PRINT _FILEEXISTS("startdir_rel.tmp"); _FILEEXISTS(ed + "startdir_rel.tmp")
OPEN ed + "startdir_rel.tmp" FOR INPUT AS #f
LINE INPUT #f, s
CLOSE #f
PRINT s
KILL "startdir_rel.tmp"
PRINT _FILEEXISTS(ed + "startdir_rel.tmp")

OPEN ENVIRON$("PWD") + "/startdir_abs.tmp" FOR OUTPUT AS #f
PRINT #f, "launch"
CLOSE #f
PRINT _FILEEXISTS(sd + "startdir_abs.tmp")
OPEN sd + "startdir_abs.tmp" FOR INPUT AS #f
LINE INPUT #f, s
CLOSE #f
PRINT s
KILL sd + "startdir_abs.tmp"
PRINT _FILEEXISTS(sd + "startdir_abs.tmp"); _STARTDIR$ = sd
SYSTEM
