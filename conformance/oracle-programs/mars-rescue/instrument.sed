# Instrumentation of mars22.bas for scripts/oracle-programs.sh (ADR-1629): the clock-seeded
# RANDOMIZE gets a fixed seed and the scripted-key setup; the main loop's INKEY$ becomes QBKey$
# and the blocking key wait of waitForKey$ takes the next scripted key (QBWait$); the pause of
# each wave's intro saves a frame first. The END that closes exitGame is kept: the exit screen
# is saved as exit.png and the file exitready made just before it, and the key that ends END's
# wait (#628) is typed by exit.input.txt, so the real exit path is run.
s/^RANDOMIZE TIMER/DIM SHARED qbFr\&, qbMax\&, qbEvery\&, qbNK%, qbWN%, qbWI%, qbKF\&(4000), qbKV$(4000), qbWK$(300): RANDOMIZE 7: QBInit/
s/d\$ = UCASE\$(INKEY\$)/d$ = UCASE$(QBKey$)/
s/^\( *\)k\$ = UCASE\$(INKEY\$)/\1k$ = UCASE$(QBWait$)/
s/^\( *\)SLEEP 3$/\1QBDump "sl" + LTRIM$(STR$(currentWave)) + "_" + LTRIM$(STR$(loopedGame)): SLEEP 3/
s/^\( *\)END$/\1QBExit: END/
