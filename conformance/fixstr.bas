' STRING * n variables: initial NULs, space padding, truncation, LEN, copy out, comparison against other strings.
$CONSOLE:ONLY
Dim f As String * 5, g As String * 3, h As String * 4
Dim s As String, i As Integer

Sub Dump (s As String)
    Dim i As Integer
    Print Len(s);
    For i = 1 To Len(s)
        Print Asc(s, i);
    Next
    Print
End Sub

Print "initial"
Print Len(f); Len(g)
s = f
Dump s
Print "pad"
f = "ab"
Print "["; f; "]"; Len(f)
s = f
Dump s
f = ""
s = f
Dump s
f = "abcde"
Print "["; f; "]"; Len(f)
Print "truncate"
f = "abcdefgh"
Print "["; f; "]"; Len(f)
g = "abcdef"
Print "["; g; "]"
f = "a" + "bcdefg"
Print "["; f; "]"
Print "exact"
g = "xyz"
Print "["; g; "]"; Len(g)
Print "padding is spaces, content kept"
f = "xy" + Chr$(0)
s = f
Dump s
f = Chr$(2) + Chr$(1)
s = f
Dump s
Print "from variable"
s = "xy"
f = s
Print "["; f; "]"
s = "abcdefghij"
f = s
Print "["; f; "]"
s = f
Print Len(s); "["; s; "]"
Print "fixed to fixed"
g = "q"
f = g
s = f
Dump s
f = "123456789"
g = f
Print "["; g; "]"
Print "comparison"
f = "ab"
Print f = "ab   "; f = "ab"; f = "ab  "
Print f = "ab" + Space$(3); f <> "ab"; f < "ac"; f > "ab"; f >= "ab   "; f <= "ab   "
h = "ab"
Print f = h; f < h; f > h
h = "abcd"
Print f = h; f < h; f > h
Print f = Chr$(97) + "b" + Space$(3)
Print "functions"
f = "ab"
Print Len(RTrim$(f)); Len(LTrim$(f)); Len(Left$(f, 3)); Len(Mid$(f, 2)); Len(f + "x")
Print "["; Right$(f, 2); "]"; "["; Left$(f, 2); "]"; "["; f + "x"; "]"
Print Asc(f, 1); Asc(f, 5)
SYSTEM
