# Makes the copy of apps/revolution/REVOLUTI.BAS whose march scripts/headless-output-test.sh times (ADR-1899): it
# answers by itself and prints, at every picture and footstep, the milliseconds since the last answer and those that the
# queue of sound still lasts. The opening's waits are left out. WAY=lost goes on to INVASION, WAY=won to YOU WON.
NR == 1 { print "$CONSOLE"; print "DIM SHARED t0#, na%" }
NR < 103 && /^SOUND 32000/ { next }
/^X\$ = INPUT\$\(1\)/ { print "X$ = \" \""; next }
/^LVL\$ = INPUT\$\(1\)/ { print "LVL$ = \"A\""; next }
/^INPUT ANS\$/ { print "Answer ANS$, A$, X%, RDCT%"; next }
/^X\$ = INKEY\$/ { print "X$ = \"x\""; next }
/^LOOP WHILE INKEY\$ = ""/ { print "Mark \"invasion\": SYSTEM" }
/^PRINT "FOR YOUR USE/ { print "Mark \"rank\": SYSTEM" }
{ print }
/^DRAW "C(0|32) X" \+ VARPTR\$\(REDCOAT/ { print "Mark \"picture\"" }
/^SOUND 37/ { print "Mark \"footstep\"" }
/^DRAW "C14 X" \+ VARPTR\$\(YOUWON/ { print "Mark \"won\"" }
END {
    print "SUB Mark (w$)"
    print "_DEST _CONSOLE: PRINT w$; INT(1000 * (TIMER(.001) - t0#)); INT(1000 * PLAY(0)): _DEST 0"
    print "END SUB"
    print "SUB Answer (r$, a$, x%, left%)"
    print "na% = na% + 1"
    print "DO WHILE na% > 1 AND PLAY(0) > 0 ' only the first answer comes while the title's sounds wait"
    print "_DELAY .01"
    print "LOOP"
    print "r$ = \"NO\""
    print "IF na% = 5 THEN r$ = MID$(a$, 4)"
    print "IF na% = 6 AND ENVIRON$(\"WAY\") = \"won\" THEN left% = 1: r$ = MID$(a$, 4)"
    print "IF na% = 6 AND ENVIRON$(\"WAY\") = \"lost\" THEN x% = 250"
    print "t0# = TIMER(.001): Mark \"answer\""
    print "END SUB"
}
