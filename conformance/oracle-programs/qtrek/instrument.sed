# Instrumentation of qtrek.bas for scripts/oracle-programs.sh (ADR-1629): the clock-seeded
# RANDOMIZE gets a fixed seed and the scripted-key setup, and every INKEY$ becomes QBKey$.
# The names of the helper (frames-helper.bas) avoid qtrek's single-letter SUB names.
s/^RANDOMIZE TIMER/DIM SHARED qbFr\&, qbMax\&, qbEvery\&, qbNK%, qbWN%, qbWI%, qbKF\&(4000), qbKV$(4000), qbWK$(300): RANDOMIZE 7: QBInit/
s/INKEY\$/QBKey$/g
