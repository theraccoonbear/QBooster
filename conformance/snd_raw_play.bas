' _SNDRAW in real time as a game feeds it: half a second of distinct nonzero stereo frames, topped up to 0.1 s ahead as SSS's MUS_Fill does, then played out until _SNDRAWLEN is 0 (scripts/sdl2-audio-test.sh compares what SDL's disk driver played with the QBRT_AUDIO_WAV capture).
' env: QBRT_AUDIO_DRAIN=realtime
$CONSOLE:ONLY
Dim r As Long, i As Long, k As Long, need As Long, total As Long, n As Long
Dim l As Single

r = _SndRate
total = r \ 2
k = 0
n = 0
Do While k < total And n < 1000
    need = Int((.1 - _SndRawLen) * r)
    For i = 1 To need
        If k < total Then
            l = (k Mod 997 + 1) / 1000
            _SndRaw l, -l
            k = k + 1
        End If
    Next
    _Delay 0.01
    n = n + 1
Loop
Print "pushed"; k = total
n = 0
Do While _SndRawLen > 0 And n < 300
    _Delay 0.01
    n = n + 1
Loop
Print "drained"; _SndRawLen = 0
_Delay 0.2
SYSTEM
