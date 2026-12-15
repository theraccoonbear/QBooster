' $EMBED written in lower case, with blanks inside the quotes, with digits in the handle, in a skipped $IF branch and never used; _EMBEDDED$ in a SUB, in a FUNCTION, as an argument and in a comparison, written in mixed case; two handles for different files.
$CONSOLE:ONLY
$embed:'./assets/embed_text.txt':'lower1'
$EMBED:'  ./assets/embed_bin.dat  ' : '  Bin2  '
$EMBED:'./assets/embed_empty.dat':'Unused'
$IF NEVER = 1 THEN
$EMBED:'./assets/no_such_file.dat':'Skipped'
$END IF

Sub Show (label As String, s As String)
    Print label;" len ="; Len(s); " first byte ="; Asc(s, 1)
End Sub

Function Count& (s As String)
    Count& = Len(s) * 2
End Function

Print "direct: "; Len(_Embedded$("lower1")); Len(_embedded$("Bin2"))
Show "sub", _EMBEDDED$("lower1")
Show "bin", _EMBEDDED$("Bin2")
Print "function:"; Count&(_EMBEDDED$("Bin2")); Count&(_EMBEDDED$("lower1"))
Print "equal:"; (_EMBEDDED$("lower1") = _EMBEDDED$("lower1")); (_EMBEDDED$("lower1") = _EMBEDDED$("Bin2"))
Print "concat:"; Len(_EMBEDDED$("lower1") + _EMBEDDED$("Bin2"))
Print "left: "; Left$(_EMBEDDED$("lower1"), 4)
SYSTEM
