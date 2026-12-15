' _SNDRAWLEN drains in real time at the device rate once samples were queued (qb64pe console-only build: 48000 Hz).
' Only coarse, timing-robust checks are printed.
' env: QBRT_AUDIO_DRAIN=realtime
$CONSOLE:ONLY
Dim i As Long
For i = 1 To 4800
    _SndRaw 0.1
Next
Print "queued"; _SndRawLen > .09
_Delay 0.3
Print "drained"; _SndRawLen
For i = 1 To 48000
    _SndRaw 0
Next
Print "second queued"; _SndRawLen > .9
_Delay 0.3
Print "partly drained"; _SndRawLen > .5; _SndRawLen < .8
_Delay 1.2
Print "empty again"; _SndRawLen
SYSTEM
