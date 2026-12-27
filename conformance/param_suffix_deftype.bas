' probes parameters next to a DEFtype: a bare name has the DEFtype, so it clashes only with a suffix or AS of that type (#591)
$CONSOLE:ONLY
DEFINT A-C
DEFSTR S-T
sa 1, 2.5
sb 3, 4
sc 5, "six"
sd "seven", 8
se 9, "ten"
SYSTEM

SUB sa (a, a!)
    PRINT a; a!
END SUB

SUB sb (b, b&)
    PRINT b; b&
END SUB

SUB sc (c, c$)
    PRINT c; c$
END SUB

SUB sd (s, s%)
    PRINT s; s%
END SUB

SUB se (t%, t)
    PRINT t%; t
END SUB
