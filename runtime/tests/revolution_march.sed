# Makes the copy of apps/revolution/REVOLUTI.BAS whose march scripts/headless-output-test.sh times (ADR-1899): it
# answers by itself and prints, at every picture and footstep, the milliseconds since the last answer and those that the
# queue of sound still lasts. The opening's waits are left out. WAY=lost goes on to INVASION, WAY=won to YOU WON.
1s/^SCREEN 13/$CONSOLE\nDIM SHARED t0#, na%: SCREEN 13/
1,102{/^SOUND 32000/d}
s/^X\$ = INPUT\$(1)/X$ = " "/
s/^LVL\$ = INPUT\$(1)/LVL$ = "A"/
s/^INPUT ANS\$/Answer ANS$, A$, X%, RDCT%/
/^DRAW "C\(0\|32\) X" + VARPTR\$(REDCOAT/a Mark "picture"
/^SOUND 37/a Mark "footstep"
/^DRAW "C14 X" + VARPTR\$(YOUWON/a Mark "won"
s/^X\$ = INKEY\$/X$ = "x"/
s/^LOOP WHILE INKEY\$ = ""/Mark "invasion": SYSTEM\n&/
s/^PRINT "FOR YOUR USE/Mark "rank": SYSTEM\n&/
$a SUB Mark (w$)\
_DEST _CONSOLE: PRINT w$; INT(1000 * (TIMER(.001) - t0#)); INT(1000 * PLAY(0)): _DEST 0\
END SUB\
SUB Answer (r$, a$, x%, left%)\
na% = na% + 1\
DO WHILE na% > 1 AND PLAY(0) > 0 ' only the first answer comes while the title's sounds wait\
_DELAY .01\
LOOP\
r$ = "NO"\
IF na% = 5 THEN r$ = MID$(a$, 4)\
IF na% = 6 AND ENVIRON$("WAY") = "won" THEN left% = 1: r$ = MID$(a$, 4)\
IF na% = 6 AND ENVIRON$("WAY") = "lost" THEN x% = 250\
t0# = TIMER(.001): Mark "answer"\
END SUB
