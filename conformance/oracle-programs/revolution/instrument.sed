# Instrumentation of REVOLUTI.BAS for scripts/oracle-programs.sh (ADR-1629, ADR-1899).
# The program seeds its random numbers from the clock three times: each becomes the same seed.
1s/^SCREEN 13/DIM SHARED qbFr\&, qbMax\&, qbEvery\&, qbNK%, qbWN%, qbWI%, qbKF\&(4000), qbKV$(4000), qbWK$(300): QBInit: SCREEN 13/
s/^RANDOMIZE TIMER/RANDOMIZE 7/
# Every wait of an animation is a SOUND nobody hears: the screen is compared before each.
s/^SOUND 32000/qbk$ = QBKey$: &/
# INPUT$(1) and INPUT stay: QBAsk saves the screen and makes the file that ENTRY.input.txt waits for
# before it types the answer.
s/^\(X\$\|LVL\$\) = INPUT\$(1)/QBAsk: &/
s/^INPUT ANS\$/QBAsk: &/
# The two loops that run until a key comes get it by call number.
s/^X\$ = INKEY\$/X$ = QBKey$/
s/^LOOP WHILE INKEY\$/LOOP WHILE QBKey$/
# The three ways out: E as an answer, the rank after a win, and the end of the text after INVASION.
s/^IF A1\$ = "A: E" THEN END/IF A1$ = "A: E" THEN QBExit: END/
s/^END/QBExit: END/
611s/^CLS/CLS: QBExit/
# qb64pe draws a string named by VARPTR$ with the length of an earlier, longer value (ADR-1597): "TA0"
# after "TA360" turns by 60, and "S1" to "S9" after "S50" are drawn as S10 to S90. qbooster draws what
# the string holds. Numbers of one length keep these ten pictures out of the comparison (ADR-1899).
s/"TA\([0-9]\)"/"TA00\1"/
s/"TA\([0-9][0-9]\)"/"TA0\1"/
s/"S\([0-9]\)"/"S0\1"/
