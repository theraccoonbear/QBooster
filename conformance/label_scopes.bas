' probes: the same label name in the module and in several SUBs and FUNCTIONs; each GOTO resolves in its own scope
$CONSOLE:ONLY
PRINT "main"
GOTO done
PRINT "skipped"
done:
PRINT "main done"
S1
S2
PRINT F1%(1)
PRINT F1%(2)
GOTO 10
PRINT "skipped"
10 PRINT "main 10"
S3
S1
SYSTEM

Sub S1
    Static calls As Integer
    calls = calls + 1
    GOTO done
    PRINT "skipped"
    done:
    PRINT "s1 done"; calls
End Sub

Sub S2
    Dim i As Integer
    For i = 1 To 3
        If i = 2 Then GOTO Done
        PRINT "s2 loop"; i
    Next
    Done:
    PRINT "s2 done"; i
End Sub

Function F1% (a%)
    Dim r%
    r% = 5
    If a% = 1 Then GOTO done
    r% = 7
    done:
    F1% = r% + 10
End Function

Sub S3
    GOTO 10
    PRINT "skipped"
    10 PRINT "s3 10"
End Sub
