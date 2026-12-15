' _SNDRATE and the _SNDRAW queue in a program with no sound device: the rate, the accumulated length in seconds, mono and stereo frames, _SNDRAWDONE.
' Draining is timing dependent in qb64pe (see snd_raw_drain), so only the accumulation is printed here.
$CONSOLE:ONLY
Dim i As Long
Dim r As Long

Function Frames& ()
    Frames& = Int(_SndRawLen * 48000 + .5)
End Function

r = _SndRate
Print "rate"; r
Print _SndRate = 48000
Print "empty"; _SndRawLen; Frames&
For i = 1 To 4800
    _SndRaw 0.1
Next
Print "mono 4800"; Frames&; _SndRawLen > .09; _SndRawLen < .11
Print Abs(_SndRawLen - 0.1) < .000001
_SndRawDone
Print "after done"; Frames&
For i = 1 To 100
    _SndRaw 0.1, 0.2
Next
Print "stereo 100"; Frames&
_SndRaw 5, -5
Print "out of range sample"; Frames&
_SndRaw 0
Print "zero"; Frames&
_SndRaw -0.25, 0.25
Print "one more"; Frames&
r = _SndRate
Print "rate again"; r
SYSTEM
