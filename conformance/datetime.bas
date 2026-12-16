' DATE$ (MM-DD-YYYY) and TIME$ (HH:MM:SS): length, separators, digit ranges, use in string expressions; no value is printed
$CONSOLE:ONLY
DIM d AS STRING, t AS STRING, i AS INTEGER, ok AS INTEGER
d = DATE$
t = TIME$
PRINT LEN(d); LEN(t)
PRINT MID$(d, 3, 1); MID$(d, 6, 1); MID$(t, 3, 1); MID$(t, 6, 1)
ok = -1
FOR i = 1 TO 10
    IF i <> 3 AND i <> 6 THEN IF MID$(d, i, 1) < "0" OR MID$(d, i, 1) > "9" THEN ok = 0
NEXT
PRINT ok
ok = -1
FOR i = 1 TO 8
    IF i <> 3 AND i <> 6 THEN IF MID$(t, i, 1) < "0" OR MID$(t, i, 1) > "9" THEN ok = 0
NEXT
PRINT ok
PRINT VAL(LEFT$(d, 2)) >= 1; VAL(LEFT$(d, 2)) <= 12; VAL(MID$(d, 4, 2)) >= 1; VAL(MID$(d, 4, 2)) <= 31
PRINT VAL(RIGHT$(DATE$, 4)) >= 2000; VAL(LEFT$(TIME$, 2)) <= 23; VAL(MID$(TIME$, 4, 2)) <= 59; VAL(RIGHT$(TIME$, 2)) <= 60
PRINT LEN(DATE$ + TIME$); RIGHT$(DATE$, 4) = MID$(d, 7, 4)
PRINT LEFT$(DATE$, 2) + "/" + MID$(DATE$, 4, 2) = LEFT$(d, 2) + "/" + MID$(d, 4, 2)
SYSTEM
