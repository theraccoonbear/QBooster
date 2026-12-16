' Probes: mono and stereo _SNDRAW samples, each also written as MKS$ of the left then the right sample with PUT (scripts/headless-output-test.sh compares the headless backend's WAV output with that file)
$CONSOLE:ONLY
DIM i AS INTEGER, v AS SINGLE, l AS SINGLE, r AS SINGLE, s AS STRING
OPEN "sndraw.bin" FOR OUTPUT AS #1
CLOSE #1
OPEN "sndraw.bin" FOR BINARY AS #1
FOR i = 0 TO 9
    v = (i - 5) / 4
    _SNDRAW v
    s = MKS$(v) + MKS$(v)
    PUT #1, , s
NEXT i
l = .125: r = -1.5
_SNDRAW l, r
s = MKS$(l) + MKS$(r)
PUT #1, , s
PRINT "bytes"; LOF(1)
CLOSE #1
SYSTEM
