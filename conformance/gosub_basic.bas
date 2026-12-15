' Probes: GOSUB/RETURN in the main module and inside SUB/FUNCTION, nested and recursive GOSUB, RETURN with a label, GOSUB from a loop, and the settings-probe pattern (module-level block entered by GOSUB, skipped by GOTO at definition, with ON ERROR GOTO ... RESUME NEXT inside).
$CONSOLE:ONLY
DIM SHARED depth AS INTEGER, total AS LONG, ioFail AS INTEGER, ioI AS INTEGER, ioOk1 AS INTEGER, ioOk2 AS INTEGER
DIM SHARED ioDir1 AS STRING, ioDir2 AS STRING, ioCur AS STRING
DIM SHARED settingsDir AS STRING

PRINT "main start"
GOSUB hello
PRINT "back in main"
GOSUB outer
PRINT "after outer"
FOR ioI = 1 TO 3
    total = total + ioI
    GOSUB addten
NEXT ioI
PRINT "total ="; total
depth = 0
GOSUB recurse
PRINT "recursion done, depth ="; depth
SubWithGosub 5
PRINT "func ="; FuncWithGosub%(7)
PRINT "label return test"
GOSUB skipper
PRINT "unreachable in normal flow? no: reached after RETURN to label"
GOTO afterlabel
landed:
PRINT "landed via RETURN landed"
afterlabel:
PRINT "settings probe pattern"
ioDir1 = "": ioDir2 = "/tmp"
GOSUB ioProbeRun
PRINT "settingsDir = '"; settingsDir; "'"
ioDir1 = "/tmp": ioDir2 = ""
GOSUB ioProbeRun
PRINT "settingsDir = '"; settingsDir; "'"
ioDir1 = "/bad": ioDir2 = "/ok"
GOSUB ioProbeRun
PRINT "settingsDir = '"; settingsDir; "'"
GOTO done

hello:
PRINT "  in hello"
RETURN

outer:
PRINT "  outer begin"
GOSUB middle
PRINT "  outer end"
RETURN

middle:
PRINT "    middle begin"
GOSUB inner
PRINT "    middle end"
RETURN

inner:
PRINT "      inner"
RETURN

addten:
total = total + 10
RETURN

recurse:
depth = depth + 1
PRINT "  depth"; depth
IF depth < 4 THEN GOSUB recurse
PRINT "  unwind"; depth
depth = depth - 1
RETURN

skipper:
PRINT "  in skipper"
RETURN landed

GOTO ioProbeEnd
ioProbeRun:
settingsDir = ""
ON ERROR GOTO ioProbeFail
FOR ioI = 1 TO 2
    ioFail = 0
    IF ioI = 1 THEN ioCur = ioDir1 ELSE ioCur = ioDir2
    IF ioCur = "" THEN ioFail = -1
    IF ioFail = 0 AND ioCur = "/bad" THEN ERROR 76
    IF ioI = 1 THEN ioOk1 = (ioFail = 0) ELSE ioOk2 = (ioFail = 0)
NEXT ioI
ON ERROR GOTO 0
IF ioOk1 THEN
    settingsDir = ioDir1
ELSEIF ioOk2 THEN
    settingsDir = ioDir2
END IF
RETURN
ioProbeFail:
ioFail = -1
RESUME NEXT
ioProbeEnd:
GOTO done

done:
PRINT "done"
SYSTEM

SUB SubWithGosub (n AS INTEGER)
    DIM acc AS INTEGER
    acc = n
    GOSUB dbl
    GOSUB dbl
    PRINT "sub acc ="; acc
    EXIT SUB
    dbl:
    acc = acc * 2
    RETURN
END SUB

FUNCTION FuncWithGosub% (n AS INTEGER)
    DIM r AS INTEGER
    r = n
    GOSUB inc
    GOSUB inc
    FuncWithGosub% = r
    EXIT FUNCTION
    inc:
    r = r + 1
    RETURN
END FUNCTION
