' _SNDRAWLEN against TIMER while the device plays: a queued second plays no faster than the clock, only falls and drains in about a second; topping up to 0.1 s as SSS's MUS_Fill does keeps the queue at the target and plays something. Prints only ranges and orderings. The device's lower bound on speed is the 4 s drain limit above: a bound on frames played per elapsed second depends on how long the audio thread is descheduled, so it is not asserted (one stall on a loaded macOS runner failed an at-least-half check; ratios measured there were 0.8 to 0.98).
' env: QBRT_AUDIO_DRAIN=realtime
$CONSOLE:ONLY
Dim i As Long, n As Long, need As Long, r As Long, pushed As Long, rose As Long
Dim t0 As Double, t As Double, q0 As Double, q As Double, qprev As Double, qmax As Double, played As Double

r = _SndRate
Print "rate positive"; r > 0
For i = 1 To r
    _SndRaw 0.01
Next
t0 = Timer(.001)
q0 = _SndRawLen
Print "a second queued"; q0 > .9; q0 <= 1
_Delay 0.25
t = Timer(.001) - t0
If t < 0 Then t = t + 86400
q = _SndRawLen
Print "some played"; q < q0
Print "no faster than the clock"; q0 - q <= t + .05
qprev = q
rose = 0
n = 0
Do While q > 0 And n < 300
    _Delay 0.01
    q = _SndRawLen
    If q > qprev Then rose = 1
    qprev = q
    n = n + 1
Loop
t = Timer(.001) - t0
If t < 0 Then t = t + 86400
Print "drained"; q = 0
Print "only fell"; rose = 0
Print "took about a second"; t > .9; t < 4

t0 = Timer(.001)
pushed = 0
qmax = 0
Do
    need = Int((.1 - _SndRawLen) * r)
    For i = 1 To need
        _SndRaw 0.01
    Next
    If need > 0 Then pushed = pushed + need
    q = _SndRawLen
    If q > qmax Then qmax = q
    _Delay 0.01
    t = Timer(.001) - t0
    If t < 0 Then t = t + 86400
Loop Until t >= .5
q = _SndRawLen
played = (pushed - q * r) / r
Print "reached the target"; qmax > .09; qmax <= .1
Print "at most the target"; q <= .1
Print "played no faster than the clock"; played <= t + .05
Print "played something"; played > 0
SYSTEM
