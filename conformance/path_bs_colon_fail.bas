' A DOS drive path or a "name:" prefix that names nothing makes every file and directory statement fail with an error and never crash (#594: libsysbase's mkdir and rename crashed on it on the Switch and Wii U targets); only whether an error was raised is printed, as its number differs by host
' requires: posix-paths
$CONSOLE:ONLY
ON ERROR GOTO handler
DIM failed AS INTEGER

OPEN "C:\x\y.txt" FOR INPUT AS #1
GOSUB report
OPEN "C:\x\y.txt" FOR OUTPUT AS #1
GOSUB report
OPEN "C:\x\y.txt" FOR APPEND AS #1
GOSUB report
OPEN "C:\x\y.txt" FOR BINARY AS #1
GOSUB report
OPEN "C:\x\y.txt" FOR RANDOM AS #1
GOSUB report
MKDIR "C:\x"
GOSUB report
RMDIR "C:\x"
GOSUB report
CHDIR "C:\x"
GOSUB report
KILL "C:\x\y.txt"
GOSUB report
NAME "C:\x" AS "C:\y"
GOSUB report
NAME "pbx_missing" AS "C:\y"
GOSUB report
NAME "C:\y" AS "pbx_missing"
GOSUB report
PRINT _FILEEXISTS("C:\x"); _DIREXISTS("C:\x"); _DIREXISTS("C:\")
SYSTEM

report:
PRINT failed
failed = 0
RETURN

handler:
failed = -1
RESUME NEXT
