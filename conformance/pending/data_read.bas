' DATA/READ/RESTORE: per-type READ conversion, RESTORE with and without a label, string data, errors 4 (out of DATA) and 13 (type mismatch).
$CONSOLE:ONLY
Dim s As String, l As Long, i As Integer, d As Double, f As Single, q As _Integer64
Dim e As Integer

On Error GoTo Trap

Print "sequential"
Read s, l, d
Print s; l; d
Read i, f, q
Print i; f; q

Print "restore label"
Restore Second
Read s, l
Print s; l
Read s, l
Print s; l

Print "restore no label"
Restore
Read s, l, d
Print s; l; d

Print "restore first label"
Restore First
Read s
Print s

Print "conversion"
Restore Conv
Read i
Print i
Read l
Print l
Read f
Print f
Read d
Print d
Read q
Print q
Read s
Print s
Read s
Print s
Read s
Print s
Read d
Print d

Print "quoted and empty"
Restore Quoted
Read s
Print "["; s; "]"
Read s
Print "["; s; "]"
Read s
Print "["; s; "]"
Read s
Print "["; s; "]"

Print "type mismatch"
Restore Mismatch
e = 0
Read l
Print "err"; e; l

Print "out of data"
Restore LastItem
Read s
Print s
e = 0
Read s
Print "err"; e
SYSTEM

Trap:
e = Err
Print "error"; Err
Resume Next

First:
Data "alpha", 11, 2.5, 7, 1.5, 123456789012
Second:
Data "beta", 22
Data "gamma", 33
Conv:
Data 12.6, -7.5, 0.1, 0.1, 4000000000, 42, 1e3, abc
Data 1E2
Quoted:
Data "a,b", , "  pad  ", plain text
Mismatch:
Data xyz
LastItem:
Data "end"
