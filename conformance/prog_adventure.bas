' Program: text adventure command parser driven by DATA statements (verbs, rooms, scripted input)
' Pending: waits on #14 (DATA/READ), #6 (arrays) and #3 (CONST, SELECT CASE)
$CONSOLE:ONLY
CONST ROOMS = 4
DIM roomName(1 TO ROOMS) AS STRING
DIM exits(1 TO ROOMS, 1 TO 4) AS INTEGER
DIM itemAt(1 TO ROOMS) AS STRING
DIM inventory(1 TO 5) AS STRING
DIM room AS INTEGER, i AS INTEGER, d AS INTEGER, n AS INTEGER, moves AS INTEGER
DIM cmd AS STRING, verb AS STRING, noun AS STRING, sp AS INTEGER, invCount AS INTEGER

FOR i = 1 TO ROOMS
    READ roomName(i)
    FOR d = 1 TO 4
        READ exits(i, d)
    NEXT d
    READ itemAt(i)
NEXT i

room = 1
PRINT "Adventure"
DO
    READ cmd
    IF cmd = "END" THEN EXIT DO
    PRINT "> "; cmd
    sp = INSTR(cmd, " ")
    IF sp > 0 THEN
        verb = LEFT$(cmd, sp - 1)
        noun = MID$(cmd, sp + 1)
    ELSE
        verb = cmd
        noun = ""
    END IF
    moves = moves + 1
    SELECT CASE verb
        CASE "look"
            PRINT "You are in the "; roomName(room); "."
            IF itemAt(room) <> "" THEN PRINT "You see a "; itemAt(room); "."
        CASE "go"
            d = 0
            SELECT CASE noun
                CASE "north": d = 1
                CASE "east": d = 2
                CASE "south": d = 3
                CASE "west": d = 4
            END SELECT
            IF d = 0 THEN
                PRINT "Which way is "; noun; "?"
            ELSEIF exits(room, d) = 0 THEN
                PRINT "You can't go that way."
            ELSE
                room = exits(room, d)
                PRINT "You walk to the "; roomName(room); "."
            END IF
        CASE "take"
            IF itemAt(room) = noun AND noun <> "" THEN
                invCount = invCount + 1
                inventory(invCount) = noun
                itemAt(room) = ""
                PRINT "Taken: "; noun
            ELSE
                PRINT "There is no "; noun; " here."
            END IF
        CASE "inv"
            IF invCount = 0 THEN
                PRINT "You carry nothing."
            ELSE
                FOR i = 1 TO invCount
                    PRINT " -"; inventory(i)
                NEXT i
            END IF
        CASE ELSE
            PRINT "I don't understand '"; verb; "'."
            moves = moves - 1
    END SELECT
LOOP
PRINT "Moves:"; moves; "Items:"; invCount; "Final room: "; roomName(room)
SYSTEM

REM name, N, E, S, W, item
DATA "hall", 2, 3, 0, 0, "lamp"
DATA "library", 0, 0, 1, 0, "book"
DATA "kitchen", 0, 0, 4, 1, ""
DATA "cellar", 3, 0, 0, 0, "key"
DATA "look", "take lamp", "take sword", "go north", "look", "take book", "dance"
DATA "go up", "go south", "go east", "go south", "take key", "inv", "go west", "look"
DATA "END"
