' _SNDRAWLEN drains in real time once samples were queued (qb64pe console-only build: 48000 Hz); prints only facts that hold for any scheduling delay.
' env: QBRT_AUDIO_DRAIN=realtime
$CONSOLE:ONLY
Dim i As Long, n As Long
For i = 1 To 24000
    _SndRaw 0.1
Next
Print "queued"; _SndRawLen > 0
n = 0
Do While _SndRawLen > 0 And n < 100
    _Delay 0.05
    n = n + 1
Loop
Print "drained"; _SndRawLen
Print "within bound"; n < 100
For i = 1 To 24000
    _SndRaw 0
Next
Print "queued again"; _SndRawLen > 0
n = 0
Do While _SndRawLen > 0 And n < 100
    _Delay 0.05
    n = n + 1
Loop
Print "drained again"; _SndRawLen
Print "within bound"; n < 100
SYSTEM
