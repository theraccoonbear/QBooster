' Unsigned 32-bit xorshift as used by SSS rng.bas: _SHL/_SHR on _UNSIGNED LONG with XOR, ~& function suffix, a ~&& mask after a signed-by-unsigned multiply, _SHR to Single in [0,1), and an unsigned array.
$CONSOLE:ONLY
Dim Shared st(1 To 3) As _Unsigned Long

Function XStep~& (v As _Unsigned Long)
    Dim w As _Unsigned Long
    w = v
    w = w Xor _SHL(w, 13)
    w = w Xor _SHR(w, 17)
    w = w Xor _SHL(w, 5)
    XStep~& = w
End Function

Function StreamState~& (m As _Unsigned Long, s As Integer)
    Dim x As _Unsigned _Integer64, v As _Unsigned Long, i As Integer
    x = (m + s * 2654435769~&&) And 4294967295~&&
    v = x
    If v = 0 Then v = 2463534242~&
    For i = 1 To 8
        v = XStep~&(v)
    Next i
    StreamState~& = v
End Function

Function Rnd32! (k As Integer)
    Dim v As _Unsigned Long
    v = st(k)
    v = XStep~&(v)
    st(k) = v
    Rnd32! = _SHR(v, 8) / 16777216
End Function

Dim i As Integer, k As Integer, seed As _Unsigned Long
Print "step"; XStep~&(1); XStep~&(2463534242~&); XStep~&(4294967295~&); XStep~&(0)
For k = 1 To 3
    st(k) = StreamState~&(12345, k)
    Print "state"; k; st(k)
Next k
seed = 4294967295~&
For k = 1 To 3
    Print "seed max"; k; StreamState~&(seed, k)
Next k
st(0 + 1) = StreamState~&(0, 1)
Print "zero seed"; st(1)
For i = 1 To 5
    Print "rnd"; Rnd32!(1); Rnd32!(2); Int(Rnd32!(3) * 10)
Next i
Print "hi"; _SHR(4294967295~&, 8); _SHL(1, 31); _SHL(3, 31); _SHR(&H80000000~&, 31)
SYSTEM
