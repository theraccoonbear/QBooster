' PLAY = with VARPTR$ for every command that takes a number: O, L, T, N, V, P, R, a note's length, @, W, Q, /, \, ^, _, Y and S, with dots, and read when the PLAY runs
$CONSOLE:ONLY
DIM n AS INTEGER, m AS INTEGER, k AS STRING
SOUND WAIT
n = 3: m = 16
PLAY "MB T=" + VARPTR$(m) + " T200 O=" + VARPTR$(n) + " L=" + VARPTR$(m) + " C D"
m = 240
PLAY "T=" + VARPTR$(m) + " C D"
FOR n = 30 TO 50 STEP 5
    PLAY "N=" + VARPTR$(n)
NEXT n
n = 8
PLAY "C=" + VARPTR$(n) + " D=" + VARPTR$(n) + ". E#=" + VARPTR$(n) + "; P=" + VARPTR$(n) + " C R=" + VARPTR$(n) + ". C,E=" + VARPTR$(n) + ",G"
n = 0
PLAY "C=" + VARPTR$(n) + " D"
n = 20
PLAY "V=" + VARPTR$(n) + " C D V50"
FOR n = 1 TO 4
    PLAY "@=" + VARPTR$(n) + " C W=" + VARPTR$(n) + " D"
NEXT n
n = 30: m = 60
PLAY "@1 Q=" + VARPTR$(n) + " L8 C D Q0"
PLAY "/=" + VARPTR$(n) + " \=" + VARPTR$(n) + " ^=" + VARPTR$(m) + " _=" + VARPTR$(n) + " C D /0 \0 ^100 _0"
PLAY "@9 Y=" + VARPTR$(n) + " C Y=" + VARPTR$(m) + " D @1"
PLAY "S=" + VARPTR$(n) + " C S=" + VARPTR$(m) + " D S50"
k = "O=" + VARPTR$(n) + " C"
FOR n = 1 TO 5
    PLAY k
NEXT n
SOUND RESUME
DO WHILE PLAY(0) + PLAY(1) + PLAY(2) + PLAY(3) > 0
    _DELAY .01
LOOP
_DELAY .1
SYSTEM
