# Instrumentation of mars22.bas for scripts/oracle-programs.sh (ADR-1629): the clock-seeded
# RANDOMIZE gets a fixed seed and the scripted-key setup; the main loop's INKEY$ becomes QBKey$
# and the blocking key wait of waitForKey$ takes the next scripted key (QBWait$); the pause of
# each wave's intro saves a frame first (the 3 s SLEEP after it is dropped). The END that closes
# exitGame is kept: the exit screen
# is saved as exit.png and the file exitready made just before it, and the key that ends END's
# wait (#628) is typed by exit.input.txt, so the real exit path is run.
s/^RANDOMIZE TIMER/DIM SHARED qbFr\&, qbMax\&, qbEvery\&, qbNK%, qbWN%, qbWI%, qbKF\&(4000), qbKV$(4000), qbWK$(300): RANDOMIZE 7: QBInit/
s/d\$ = UCASE\$(INKEY\$)/d$ = UCASE$(QBKey$)/
s/^\( *\)k\$ = UCASE\$(INKEY\$)/\1k$ = UCASE$(QBWait$)/
s/^\( *\)SLEEP 3$/\1QBDump "sl" + LTRIM$(STR$(currentWave)) + "_" + LTRIM$(STR$(loopedGame))/
s/^\( *\)END$/\1QBExit: END/
# The three waits the clock paces (the 10 ms busy-wait that ends each main-loop pass, the 1 s "GET READY!"
# wait and the 0.3 s key-flush loop of waitForKey$) read TIMER and nothing else does, so with the waits
# gone the game state, the keys (by call count) and the frames are the same, and the run time no longer
# depends on the machine's load (#651).
s/WHILE (ABS(TIMER - idle) < \.01)/WHILE 0/
s/WHILE ABS(TIMER - idle) < 1$/WHILE 0/
s/WHILE ABS(TIMER - t) < \.3$/WHILE 0/
