' Probes SUB and FUNCTION parameters that the body never uses: by value, by reference, arrays, strings, TYPEs, and a fixed-length string argument
$CONSOLE:ONLY
Type Pt
    x As Integer
    y As Long
End Type
Dim p As Pt
Dim a(1 To 3) As Integer
Dim s(1 To 2) As String
Dim f As String * 5
Dim n As Integer
f = "abc"
n = 4
p.x = 1
NoUse1 (n)
NoUse1 n
NoUse2 n, 2.5, "text", f, p, a(), s()
Print NoUse3&(n)
Print NoUse4$(f, p)
Print NoUse5#(a(), s())
Print n; p.x; a(1); s(1); f
SYSTEM

Sub NoUse1 (v As Integer)
    Print "NoUse1"
End Sub

Sub NoUse2 (i As Integer, d As Double, t As String, fs As String, u As Pt, arr() As Integer, sarr() As String)
    Print "NoUse2"
End Sub

Function NoUse3& (v As Integer)
    NoUse3& = 1
End Function

Function NoUse4$ (fs As String, u As Pt)
    NoUse4$ = "four"
End Function

Function NoUse5# (arr() As Integer, sarr() As String)
    NoUse5# = 2.5
End Function
