' DEEPCABLE: a survey drone lays fibre cable through cave chambers.
' An original game written for this project (licence: the project's own, see LICENSE).
'
' The cable is the drone's body. Collect violet ore cores (each lengthens the cable) and gems
' (a timed bonus) to clear a chamber; hitting rock or the cable costs a battery cell.
'
' usage: deepcable [--seed N] [--script FILE]
'   --seed N       fixes the random generator (otherwise RANDOMIZE TIMER)
'   --script FILE  test hooks, used by the oracle harness (conformance/oracle-programs/deepcable/):
'                  keys come from FILE instead of the keyboard, the tick rate limit is skipped, and
'                  PNG frames and a state trace are written to the current directory. One line each:
'                    key POLL TOKEN   ReadKey$ returns TOKEN (up down left right enter space esc,
'                                     or one character) at poll number POLL
'                    every K          save fNNNNN.png at every Kth poll
'                    marks            save mNN-NAME.png at each milestone of the game
'                    prefix NAME      names of saved files start with NAME (before trace)
'                    trace            write trace.csv: one row of the game's state per poll
'                    max N            after poll N: save final.png and end
'
' Controls: arrows or WASD steer, P pauses, M toggles sound, ESC leaves, ENTER or SPACE confirms.
' The drone moves one cell per tick and the game reads one key per tick, so a run depends only on
' the seed and the keys, never on the clock.

CONST GW = 40, GH = 22
CONST OY = 16
CONST MAXCAB = 880
CONST NCH = 4

CONST TFLOOR = 0, TROCK = 1, TCABLE = 2, TORE = 3, TGEM = 4
CONST DNORTH = 0, DEAST = 1, DSOUTH = 2, DWEST = 3

CONST CVOID = 0, CROCK = 1, CSHADE = 2, CEDGE = 3, CFLOOR = 4, CDOT = 5
CONST CCABLE = 6, CGLINT = 7, CDRONE = 8, CEYE = 9, CORE = 10, COREP = 11
CONST CTEXT = 12, CWARN = 13, CGOLD = 14, CWHITE = 15, CPULSE = 16

TYPE Chamber
    nm AS STRING * 14
    sc AS INTEGER
    sr AS INTEGER
    sd AS INTEGER
    quota AS INTEGER
    nrect AS INTEGER
END TYPE

DIM SHARED ch(1 TO NCH) AS Chamber
DIM SHARED rect(1 TO NCH, 1 TO 8, 0 TO 3) AS INTEGER
DIM SHARED grid(0 TO GW - 1, 0 TO GH - 1) AS INTEGER
DIM SHARED cabC(0 TO MAXCAB - 1) AS INTEGER, cabR(0 TO MAXCAB - 1) AS INTEGER
DIM SHARED cabN(0 TO MAXCAB - 1) AS LONG
DIM SHARED qHead AS INTEGER, qTail AS INTEGER, qLen AS INTEGER, segNo AS LONG
DIM SHARED dC AS INTEGER, dR AS INTEGER, dDir AS INTEGER, dGrow AS INTEGER
DIM SHARED score AS LONG, hiScore AS LONG, nextExtra AS LONG
DIM SHARED lives AS INTEGER, level AS INTEGER, oreLeft AS INTEGER, quota AS INTEGER, chNo AS INTEGER
DIM SHARED oreC AS INTEGER, oreR AS INTEGER, gemC AS INTEGER, gemR AS INTEGER, gemT AS INTEGER
DIM SHARED tickN AS LONG, soundOn AS INTEGER, sparkOn AS INTEGER
DIM SHARED oreSpr(0 TO 40) AS INTEGER, gemSpr(0 TO 40) AS INTEGER, sparkSpr(0 TO 40) AS INTEGER

' test hooks (--script)
DIM SHARED scripted AS INTEGER, marksOn AS INTEGER, traceOn AS INTEGER
DIM SHARED pollN AS LONG, maxPoll AS LONG, everyK AS LONG, markN AS INTEGER, nKeys AS INTEGER
DIM SHARED keyAt(1 TO 600) AS LONG, keyRaw(1 TO 600) AS STRING
DIM SHARED framePfx AS STRING

DIM seed AS LONG
Startup seed
IF seed >= 0 THEN RANDOMIZE seed ELSE RANDOMIZE TIMER
SCREEN 13
SetPalette
BuildSprites
LoadChambers
soundOn = -1
hiScore = 0
DO WHILE TitleScreen%
    PlayGame
LOOP
EndProgram

' ---------------------------------------------------------------- start up, keys, hooks

SUB Startup (seed AS LONG)
    DIM i AS INTEGER, a AS STRING, script AS STRING
    seed = -1
    script = ""
    FOR i = 1 TO _COMMANDCOUNT
        a = COMMAND$(i)
        IF a = "--seed" AND i < _COMMANDCOUNT THEN seed = VAL(COMMAND$(i + 1))
        IF a = "--script" AND i < _COMMANDCOUNT THEN script = COMMAND$(i + 1)
    NEXT
    IF LEN(script) > 0 THEN LoadScript script
END SUB

SUB LoadScript (fname AS STRING)
    DIM l AS STRING, cmd AS STRING, rest AS STRING, p AS INTEGER
    scripted = -1
    OPEN fname FOR INPUT AS #1
    DO WHILE NOT EOF(1)
        LINE INPUT #1, l
        l = LTRIM$(RTRIM$(l))
        IF LEN(l) > 0 AND LEFT$(l, 1) <> "'" THEN
            p = INSTR(l, " ")
            IF p = 0 THEN cmd = l: rest = "" ELSE cmd = LEFT$(l, p - 1): rest = MID$(l, p + 1)
            SELECT CASE cmd
                CASE "every": everyK = VAL(rest)
                CASE "max": maxPoll = VAL(rest)
                CASE "marks": marksOn = -1
                CASE "prefix": framePfx = rest
                CASE "trace"
                    traceOn = -1
                    OPEN framePfx + "trace.csv" FOR OUTPUT AS #2
                CASE "key"
                    p = INSTR(rest, " ")
                    nKeys = nKeys + 1
                    keyAt(nKeys) = VAL(LEFT$(rest, p - 1))
                    keyRaw(nKeys) = RawKey$(MID$(rest, p + 1))
            END SELECT
        END IF
    LOOP
    CLOSE #1
END SUB

FUNCTION RawKey$ (tok AS STRING)
    SELECT CASE tok
        CASE "up": RawKey$ = CHR$(0) + "H"
        CASE "down": RawKey$ = CHR$(0) + "P"
        CASE "left": RawKey$ = CHR$(0) + "K"
        CASE "right": RawKey$ = CHR$(0) + "M"
        CASE "enter": RawKey$ = CHR$(13)
        CASE "space": RawKey$ = " "
        CASE "esc": RawKey$ = CHR$(27)
        CASE ELSE: RawKey$ = tok
    END SELECT
END FUNCTION

' One poll: the only place the game reads a key. Returns U D L R ENTER SPACE ESC or a letter.
FUNCTION ReadKey$
    DIM raw AS STRING, i AS INTEGER
    pollN = pollN + 1
    raw = ""
    IF scripted THEN
        FOR i = 1 TO nKeys
            IF keyAt(i) = pollN THEN raw = keyRaw(i)
        NEXT
        IF everyK > 0 THEN
            IF pollN MOD everyK = 0 THEN SaveFrame "f" + RIGHT$("00000" + LTRIM$(STR$(pollN)), 5)
        END IF
        IF traceOn THEN
            WRITE #2, pollN, tickN, dC, dR, dDir, qLen, oreC, oreR, gemC, gemR, gemT, oreLeft, score, lives, level
        END IF
        IF maxPoll > 0 AND pollN >= maxPoll THEN
            SaveFrame "final"
            EndProgram
        END IF
    ELSE
        raw = INKEY$
    END IF
    ReadKey$ = NormKey$(raw)
END FUNCTION

FUNCTION NormKey$ (raw AS STRING)
    NormKey$ = ""
    IF LEN(raw) = 2 THEN
        SELECT CASE ASC(RIGHT$(raw, 1))
            CASE 72: NormKey$ = "U"
            CASE 80: NormKey$ = "D"
            CASE 75: NormKey$ = "L"
            CASE 77: NormKey$ = "R"
        END SELECT
    ELSEIF LEN(raw) = 1 THEN
        SELECT CASE UCASE$(raw)
            CASE "W": NormKey$ = "U"
            CASE "S": NormKey$ = "D"
            CASE "A": NormKey$ = "L"
            CASE "D": NormKey$ = "R"
            CASE CHR$(13): NormKey$ = "ENTER"
            CASE CHR$(27): NormKey$ = "ESC"
            CASE " ": NormKey$ = "SPACE"
            CASE ELSE: NormKey$ = UCASE$(raw)
        END SELECT
    END IF
END FUNCTION

SUB SaveFrame (nm AS STRING)
    _SAVEIMAGE framePfx + nm + ".png"
END SUB

SUB Mark (nm AS STRING)
    IF marksOn THEN
        markN = markN + 1
        SaveFrame "m" + RIGHT$("0" + LTRIM$(STR$(markN)), 2) + "-" + nm
    END IF
END SUB

SUB Pace (hz AS INTEGER)
    IF NOT scripted THEN _LIMIT hz
END SUB

SUB EndProgram
    IF traceOn THEN CLOSE #2
    SYSTEM
END SUB

' ---------------------------------------------------------------- palette, sprites, chambers

SUB Pal (i AS INTEGER, r AS INTEGER, g AS INTEGER, b AS INTEGER)
    PALETTE i, r + g * 256 + b * 65536
END SUB

SUB SetPalette
    Pal CVOID, 0, 0, 3
    Pal CROCK, 24, 15, 10
    Pal CSHADE, 15, 9, 7
    Pal CEDGE, 41, 29, 19
    Pal CFLOOR, 5, 10, 13
    Pal CDOT, 9, 17, 22
    Pal CCABLE, 58, 30, 8
    Pal CGLINT, 63, 54, 38
    Pal CDRONE, 18, 50, 56
    Pal CEYE, 63, 63, 48
    Pal CORE, 30, 8, 46
    Pal COREP, 46, 18, 63
    Pal CTEXT, 44, 58, 63
    Pal CWARN, 60, 12, 12
    Pal CGOLD, 63, 50, 8
    Pal CWHITE, 63, 63, 63
    Pal CPULSE, 8, 20, 30
END SUB

' Palette animation: the ore glows, driven by the tick count
SUB Glow (t AS LONG)
    DIM p AS INTEGER
    p = t MOD 16
    IF p > 8 THEN p = 16 - p
    Pal COREP, 34 + p * 3, 12 + p * 2, 50 + p
    Pal CPULSE, 8 + p * 3, 20 + p * 2, 30 + p
END SUB

SUB BuildSprites
    CLS
    ' ore core: a faceted violet stone
    LINE (0, 0)-(7, 7), CFLOOR, BF
    CIRCLE (3, 3), 3, CORE
    PAINT (3, 3), COREP, CORE
    PSET (2, 1), CWHITE
    PSET (1, 2), CWHITE
    LINE (4, 3)-(5, 5), CORE
    GET (0, 0)-(7, 7), oreSpr
    ' gem: a gold diamond
    LINE (8, 0)-(15, 7), CFLOOR, BF
    LINE (11, 0)-(14, 3), CGOLD
    LINE (14, 3)-(11, 7), CGOLD
    LINE (11, 7)-(8, 3), CGOLD
    LINE (8, 3)-(11, 0), CGOLD
    PAINT (11, 3), CWHITE, CGOLD
    GET (8, 0)-(15, 7), gemSpr
    ' twinkle: a small cross, put with XOR
    LINE (16, 0)-(23, 7), 0, BF
    LINE (17, 3)-(22, 4), CWHITE, BF
    LINE (19, 1)-(20, 6), CWHITE, BF
    GET (16, 0)-(23, 7), sparkSpr
    CLS
END SUB

SUB LoadChambers
    DIM i AS INTEGER, j AS INTEGER, k AS INTEGER, n AS STRING
    RESTORE chamberData
    FOR i = 1 TO NCH
        READ n, ch(i).sc, ch(i).sr, ch(i).sd, ch(i).quota, ch(i).nrect
        ch(i).nm = n
        FOR j = 1 TO ch(i).nrect
            FOR k = 0 TO 3
                READ rect(i, j, k)
            NEXT
        NEXT
    NEXT
END SUB

chamberData:
DATA "ENTRY SHAFT", 4, 10, 1, 5, 1
DATA 17, 7, 22, 12
DATA "TWIN PILLARS", 4, 10, 1, 6, 2
DATA 9, 4, 11, 16, 28, 4, 30, 16
DATA "THE MAW", 4, 10, 1, 7, 7
DATA 6, 1, 8, 8, 16, 1, 18, 12, 26, 1, 28, 8, 35, 1, 36, 10
DATA 11, 13, 13, 20, 21, 9, 23, 20, 31, 13, 33, 20
DATA "CROSSWORK", 4, 3, 1, 8, 3
DATA 1, 6, 26, 7, 13, 13, 38, 14, 33, 2, 35, 4

' ---------------------------------------------------------------- drawing

FUNCTION IsRock% (c AS INTEGER, r AS INTEGER)
    IF c < 0 OR r < 0 OR c >= GW OR r >= GH THEN
        IsRock% = -1
    ELSE
        IsRock% = (grid(c, r) = TROCK)
    END IF
END FUNCTION

SUB DrawCell (c AS INTEGER, r AS INTEGER)
    DIM x AS INTEGER, y AS INTEGER
    x = c * 8
    y = OY + r * 8
    SELECT CASE grid(c, r)
        CASE TROCK
            LINE (x, y)-(x + 7, y + 7), CROCK, BF
            IF NOT IsRock%(c, r - 1) THEN LINE (x, y)-(x + 7, y), CEDGE
            IF NOT IsRock%(c - 1, r) THEN LINE (x, y)-(x, y + 7), CEDGE
            IF NOT IsRock%(c, r + 1) THEN LINE (x, y + 7)-(x + 7, y + 7), CSHADE
            IF NOT IsRock%(c + 1, r) THEN LINE (x + 7, y)-(x + 7, y + 7), CSHADE
            IF (c * 7 + r * 13) MOD 5 = 0 THEN PSET (x + 3, y + 4), CSHADE
            IF (c * 3 + r * 5) MOD 7 = 0 THEN PSET (x + 5, y + 2), CEDGE
        CASE ELSE
            LINE (x, y)-(x + 7, y + 7), CFLOOR, BF
            IF (c + r) MOD 2 = 0 THEN PSET (x + 3, y + 3), CDOT
            IF grid(c, r) = TORE THEN PUT (x, y), oreSpr, PSET
            IF grid(c, r) = TGEM THEN PUT (x, y), gemSpr, PSET
    END SELECT
END SUB

SUB DrawField
    DIM c AS INTEGER, r AS INTEGER
    CLS
    FOR r = 0 TO GH - 1
        FOR c = 0 TO GW - 1
            DrawCell c, r
        NEXT
    NEXT
END SUB

' A cable cell: a node, with an arm towards the neighbour on each side along the cable
SUB DrawCable (i AS INTEGER)
    DIM c AS INTEGER, r AS INTEGER, x AS INTEGER, y AS INTEGER, j AS INTEGER, k AS INTEGER
    c = cabC(i)
    r = cabR(i)
    x = c * 8
    y = OY + r * 8
    DrawCell c, r
    FOR k = 0 TO 1
        j = -1
        IF k = 0 AND i <> qTail THEN j = (i + MAXCAB - 1) MOD MAXCAB ELSE j = -1
        IF k = 1 AND i <> qHead THEN j = (i + 1) MOD MAXCAB
        IF j >= 0 THEN
            IF cabC(j) > c THEN LINE (x + 4, y + 3)-(x + 7, y + 4), CCABLE, BF
            IF cabC(j) < c THEN LINE (x, y + 3)-(x + 3, y + 4), CCABLE, BF
            IF cabR(j) > r THEN LINE (x + 3, y + 4)-(x + 4, y + 7), CCABLE, BF
            IF cabR(j) < r THEN LINE (x + 3, y)-(x + 4, y + 3), CCABLE, BF
        END IF
    NEXT
    LINE (x + 2, y + 2)-(x + 5, y + 5), CCABLE, BF
    PSET (x + 3, y + 3), CGLINT
    IF cabN(i) MOD 5 = 0 THEN LINE (x + 4, y + 4)-(x + 5, y + 5), CGOLD, BF
END SUB

SUB DrawDrone (c AS INTEGER, r AS INTEGER, dir AS INTEGER, t AS LONG)
    DIM x AS INTEGER, y AS INTEGER
    x = c * 8
    y = OY + r * 8
    DrawCell c, r
    LINE (x + 1, y + 1)-(x + 6, y + 6), CDRONE, BF
    PRESET (x + 1, y + 1)
    PRESET (x + 6, y + 1)
    PRESET (x + 1, y + 6)
    PRESET (x + 6, y + 6)
    SELECT CASE dir
        CASE DEAST
            LINE (x + 5, y + 2)-(x + 6, y + 2), CEYE
            LINE (x + 5, y + 5)-(x + 6, y + 5), CEYE
            PSET (x, y + 3), CWARN
            PSET (x, y + 4), CWARN
        CASE DWEST
            LINE (x + 1, y + 2)-(x + 2, y + 2), CEYE
            LINE (x + 1, y + 5)-(x + 2, y + 5), CEYE
            PSET (x + 7, y + 3), CWARN
            PSET (x + 7, y + 4), CWARN
        CASE DNORTH
            LINE (x + 2, y + 1)-(x + 2, y + 2), CEYE
            LINE (x + 5, y + 1)-(x + 5, y + 2), CEYE
            PSET (x + 3, y + 7), CWARN
            PSET (x + 4, y + 7), CWARN
        CASE DSOUTH
            LINE (x + 2, y + 5)-(x + 2, y + 6), CEYE
            LINE (x + 5, y + 5)-(x + 5, y + 6), CEYE
            PSET (x + 3, y), CWARN
            PSET (x + 4, y), CWARN
    END SELECT
    IF (t \ 4) MOD 2 = 0 THEN PSET (x + 3, y + 3), CGOLD ELSE PSET (x + 3, y + 3), CEYE
END SUB

SUB DrawHud
    DIM i AS INTEGER, px AS INTEGER, w AS INTEGER
    LINE (0, 0)-(319, OY - 1), CVOID, BF
    COLOR CTEXT, CVOID
    LOCATE 1, 1
    PRINT USING "SCORE ######"; score;
    LOCATE 1, 16
    PRINT USING "DEPTH ##"; level;
    LOCATE 2, 1
    PRINT RTRIM$(ch(chNo).nm);
    FOR i = 1 TO 5
        px = 190 + i * 13
        LINE (px, 1)-(px + 9, 7), CTEXT, B
        PSET (px + 10, 4), CTEXT
        IF i <= lives THEN PAINT (px + 2, 4), CDRONE, CTEXT
    NEXT
    LINE (130, 9)-(311, 14), CTEXT, B
    IF quota > 0 THEN w = (quota - oreLeft) * 178 \ quota ELSE w = 0
    IF w > 0 THEN LINE (132, 11)-(131 + w, 12), COREP, BF
END SUB

SUB Footer (msg AS STRING)
    COLOR CTEXT, CVOID
    LOCATE 25, 1
    PRINT LEFT$(msg + SPACE$(39), 39);
END SUB

' Text enlarged: the string is printed at the top left, read back with POINT, and drawn in blocks
SUB BigText (s AS STRING, x0 AS INTEGER, y0 AS INTEGER, sc AS INTEGER)
    DIM px AS INTEGER, py AS INTEGER, w AS INTEGER, col AS INTEGER
    COLOR CWHITE, CVOID
    LOCATE 1, 1
    PRINT s;
    w = LEN(s) * 8
    FOR py = 0 TO 7
        FOR px = 0 TO w - 1
            IF POINT(px, py) <> CVOID THEN
                LINE (x0 + px * sc + 2, y0 + py * sc + 2)-(x0 + px * sc + sc + 1, y0 + py * sc + sc + 1), CSHADE, BF
            END IF
        NEXT
    NEXT
    FOR py = 0 TO 7
        FOR px = 0 TO w - 1
            IF POINT(px, py) <> CVOID THEN
                IF py < 3 THEN col = CGLINT ELSE col = CCABLE
                LINE (x0 + px * sc, y0 + py * sc)-(x0 + px * sc + sc - 1, y0 + py * sc + sc - 1), col, BF
            END IF
        NEXT
    NEXT
    LINE (0, 0)-(w - 1, 7), CVOID, BF
END SUB

SUB Panel (x1 AS INTEGER, y1 AS INTEGER, x2 AS INTEGER, y2 AS INTEGER)
    LINE (x1, y1)-(x2, y2), CTEXT, B
    PAINT (x1 + 4, y1 + 4), CVOID, CTEXT
    LINE (x1 + 2, y1 + 2)-(x2 - 2, y2 - 2), CSHADE, B, &HF0F0
END SUB

' ---------------------------------------------------------------- sound

SUB Jingle (kind AS INTEGER, n AS INTEGER)
    IF NOT soundOn THEN EXIT SUB
    SELECT CASE kind
        CASE 1: PLAY "MB T240 L32 O" + LTRIM$(STR$(3 + n MOD 3)) + " C E G"
        CASE 2: PLAY "MB T200 L16 O4 E G > C E"
        CASE 3: PLAY "MB T150 L8 O2 C E G > C4"
        CASE 4: PLAY "MB T100 L4 O3 G E C"
        CASE 5: PLAY "MB T160 L16 O3 C D E F G A B > C"
    END SELECT
END SUB

SUB Thud
    IF NOT soundOn THEN EXIT SUB
    SOUND 330, 1
    SOUND 180, 1
    SOUND 90, 2
END SUB

' ---------------------------------------------------------------- the title

FUNCTION TitleScreen%
    DIM k AS STRING, i AS INTEGER, a AS LONG, x AS INTEGER, xx AS INTEGER
    CLS
    VIEW
    BigText "DEEPCABLE", 20, 34, 3
    LINE (0, 0)-(319, 5), CROCK, BF
    FOR i = 0 TO 12
        x = i * 25 + 4
        LINE (x, 6)-(x + 12, 6), CEDGE
        LINE (x, 6)-(x + 6, 8 + (i * 37) MOD 19), CEDGE
        LINE (x + 12, 6)-(x + 6, 8 + (i * 37) MOD 19), CEDGE
        PAINT (x + 6, 7), CROCK, CEDGE
    NEXT
    COLOR CGOLD, CVOID
    LOCATE 10, 9
    PRINT "A SURVEY DRONE LAYS CABLE";
    ' an ore core and a gem, drawn with DRAW (S8 doubles the size)
    DRAW "BM28,112 S8 C10 M+4,+4 M-4,+4 M-4,-4 M+4,-4"
    PAINT (28, 120), COREP, CORE
    DRAW "BM292,110 S4 C14 M+9,+9 M-9,+9 M-9,-9 M+9,-9"
    PAINT (292, 119), CWHITE, CGOLD
    LOCATE 12, 7
    PRINT CHR$(201); STRING$(24, 205); CHR$(187);
    BoxLine 13, "ENTER    lay cable"
    BoxLine 14, "ARROWS   steer / WASD"
    BoxLine 15, "P pause  M sound"
    BoxLine 16, "ESC      leave"
    LOCATE 17, 7
    PRINT CHR$(200); STRING$(24, 205); CHR$(188);
    COLOR CTEXT, CVOID
    LOCATE 19, 9
    PRINT USING "BEST SCORE ######"; hiScore;
    ShowSound
    LINE (16, 176)-(303, 176), CCABLE, , &HCCCC
    Mark "title"
    a = 0
    DO
        k = ReadKey$
        SELECT CASE k
            CASE "ENTER", "SPACE": TitleScreen% = -1: EXIT FUNCTION
            CASE "ESC": TitleScreen% = 0: EXIT FUNCTION
            CASE "M"
                soundOn = NOT soundOn
                ShowSound
                Jingle 1, 1
        END SELECT
        ' a drone crawls along the cable at the bottom, pulling more of it
        a = a + 1
        xx = 16 + (a * 4) MOD 288
        IF xx < 24 THEN LINE (0, 168)-(319, 183), CVOID, BF: LINE (16, 176)-(303, 176), CCABLE, , &HCCCC
        LINE (16, 174)-(xx, 177), CCABLE, BF
        LINE (xx + 1, 170)-(xx + 8, 181), CVOID, BF
        LINE (xx + 1, 171)-(xx + 8, 180), CDRONE, BF
        LINE (xx + 6, 173)-(xx + 7, 174), CEYE, BF
        LINE (xx + 6, 177)-(xx + 7, 178), CEYE, BF
        Glow a
        Pace 30
    LOOP
END FUNCTION

SUB BoxLine (row AS INTEGER, txt AS STRING)
    LOCATE row, 7
    PRINT CHR$(186); " "; LEFT$(txt + SPACE$(22), 22); " "; CHR$(186);
END SUB

SUB ShowSound
    COLOR CTEXT, CVOID
    LOCATE 21, 11
    IF soundOn THEN PRINT "SOUND ON "; ELSE PRINT "SOUND OFF";
END SUB

' ---------------------------------------------------------------- one game

SUB PlayGame
    DIM again AS INTEGER, res AS INTEGER
    DO
        score = 0
        lives = 3
        level = 1
        nextExtra = 500
        DO
            res = Chamber%
            IF res = 1 THEN level = level + 1
        LOOP WHILE res = 1
        IF res = 2 THEN again = GameOver% ELSE again = 0
    LOOP WHILE again
END SUB

' Plays chambers until one ends: 1 cleared, 2 out of battery cells, 3 left with ESC
FUNCTION Chamber%
    DIM res AS INTEGER, bonus AS INTEGER
    chNo = ((level - 1) MOD NCH) + 1
    quota = ch(chNo).quota + (level - 1) \ NCH
    DO
        LoadChamber
        DrawField
        DrawHud
        IF NOT Splash% THEN Chamber% = 3: EXIT FUNCTION
        res = RunAttempt%
        SELECT CASE res
            CASE 1
                bonus = 100 + 25 * lives
                AddScore bonus
                ClearAnim bonus
                Chamber% = 1
                EXIT FUNCTION
            CASE 2
                lives = lives - 1
                CrashAnim
                IF lives = 0 THEN Chamber% = 2: EXIT FUNCTION
            CASE ELSE
                Chamber% = 3
                EXIT FUNCTION
        END SELECT
    LOOP
END FUNCTION

SUB LoadChamber
    DIM i AS INTEGER, c AS INTEGER, r AS INTEGER, x AS INTEGER, y AS INTEGER
    FOR r = 0 TO GH - 1
        FOR c = 0 TO GW - 1
            IF c = 0 OR r = 0 OR c = GW - 1 OR r = GH - 1 THEN grid(c, r) = TROCK ELSE grid(c, r) = TFLOOR
        NEXT
    NEXT
    FOR i = 1 TO ch(chNo).nrect
        FOR y = rect(chNo, i, 1) TO rect(chNo, i, 3)
            FOR x = rect(chNo, i, 0) TO rect(chNo, i, 2)
                grid(x, y) = TROCK
            NEXT
        NEXT
    NEXT
    qHead = 3
    qTail = 0
    qLen = 4
    segNo = 0
    dC = ch(chNo).sc
    dR = ch(chNo).sr
    dDir = ch(chNo).sd
    dGrow = 0
    FOR i = 0 TO 3
        cabC(i) = dC - 3 + i
        cabR(i) = dR
        cabN(i) = segNo
        segNo = segNo + 1
        grid(cabC(i), cabR(i)) = TCABLE
    NEXT
    oreLeft = quota
    gemT = 0
    gemC = -1
    oreC = -1
    sparkOn = 0
    tickN = 0
    SpawnOre
    FOR i = 0 TO 3
        DrawCable i
    NEXT
    DrawDrone dC, dR, dDir, 0
END SUB

SUB SpawnOre
    DIM n AS INTEGER, c AS INTEGER, r AS INTEGER
    FOR n = 1 TO 300
        c = 1 + INT(RND * (GW - 2))
        r = 1 + INT(RND * (GH - 2))
        IF grid(c, r) = TFLOOR AND ABS(c - dC) + ABS(r - dR) >= 4 THEN
            grid(c, r) = TORE
            oreC = c
            oreR = r
            DrawCell c, r
            EXIT SUB
        END IF
    NEXT
END SUB

SUB SpawnGem
    DIM n AS INTEGER, c AS INTEGER, r AS INTEGER
    FOR n = 1 TO 300
        c = 1 + INT(RND * (GW - 2))
        r = 1 + INT(RND * (GH - 2))
        IF grid(c, r) = TFLOOR AND ABS(c - dC) + ABS(r - dR) >= 4 THEN
            grid(c, r) = TGEM
            gemC = c
            gemR = r
            gemT = 50
            DrawCell c, r
            EXIT SUB
        END IF
    NEXT
END SUB

' The chamber's name and the dive prompt; returns 0 when ESC is pressed
FUNCTION Splash%
    DIM k AS STRING
    Panel 36, 64, 283, 128
    COLOR CGOLD, CVOID
    LOCATE 10, 7
    PRINT "CHAMBER "; LTRIM$(STR$(level)); "  "; RTRIM$(ch(chNo).nm);
    COLOR CTEXT, CVOID
    LOCATE 12, 7
    PRINT USING "CORES NEEDED ##   CELLS #"; quota; lives;
    LOCATE 14, 7
    PRINT "ENTER to dive, ESC to leave";
    Mark "splash"
    DO
        k = ReadKey$
        Pace 30
    LOOP UNTIL k = "ENTER" OR k = "SPACE" OR k = "ESC"
    Splash% = (k <> "ESC")
    DrawField
    RedrawCable
    DrawHud
    Footer "ARROWS/WASD STEER  P PAUSE  ESC LEAVE"
END FUNCTION

SUB RedrawCable
    DIM i AS INTEGER, n AS INTEGER
    i = qTail
    FOR n = 1 TO qLen
        IF i = qHead THEN DrawDrone dC, dR, dDir, 0 ELSE DrawCable i
        i = (i + 1) MOD MAXCAB
    NEXT
END SUB

' Runs a chamber attempt: 1 cleared, 2 crashed, 3 ESC
FUNCTION RunAttempt%
    DIM k AS STRING, want AS INTEGER, st AS INTEGER, rate AS INTEGER
    Mark "start"
    DO
        k = ReadKey$
        want = -1
        SELECT CASE k
            CASE "U": want = DNORTH
            CASE "R": want = DEAST
            CASE "D": want = DSOUTH
            CASE "L": want = DWEST
            CASE "ESC": RunAttempt% = 3: EXIT FUNCTION
            CASE "M"
                soundOn = NOT soundOn
            CASE "P"
                PauseGame
        END SELECT
        IF want >= 0 THEN
            IF want <> (dDir + 2) MOD 4 THEN dDir = want
        END IF
        st = Advance%
        IF st <> 0 THEN RunAttempt% = st: EXIT FUNCTION
        Ambient
        rate = 7 + level * 2
        IF rate > 22 THEN rate = 22
        Pace rate
    LOOP
END FUNCTION

SUB PauseGame
    DIM k AS STRING
    Footer "PAUSED - P TO CONTINUE"
    Mark "pause"
    DO
        k = ReadKey$
        Pace 30
    LOOP UNTIL k = "P"
    Footer "ARROWS/WASD STEER  P PAUSE  ESC LEAVE"
END SUB

' Palette glow, gem timer and the twinkle
SUB Ambient
    Glow tickN
    IF gemT > 0 THEN
        gemT = gemT - 1
        IF gemT = 0 THEN
            grid(gemC, gemR) = TFLOOR
            DrawCell gemC, gemR
            gemC = -1
        ELSEIF gemT < 14 THEN
            IF gemT MOD 2 = 0 THEN
                LINE (gemC * 8, OY + gemR * 8)-(gemC * 8 + 7, OY + gemR * 8 + 7), CFLOOR, BF
            ELSE
                DrawCell gemC, gemR
            END IF
        END IF
    END IF
    IF tickN MOD 6 = 0 AND oreC >= 0 THEN
        PUT (oreC * 8, OY + oreR * 8), sparkSpr, XOR
        sparkOn = NOT sparkOn
    END IF
END SUB

SUB RemoveTail
    DIM t AS INTEGER
    t = qTail
    grid(cabC(t), cabR(t)) = TFLOOR
    DrawCell cabC(t), cabR(t)
    qTail = (qTail + 1) MOD MAXCAB
    qLen = qLen - 1
    DrawCable qTail
END SUB

' One tick: 0 moved, 1 chamber cleared, 2 crashed
FUNCTION Advance%
    DIM nc AS INTEGER, nr AS INTEGER, t AS INTEGER, oldHead AS INTEGER
    tickN = tickN + 1
    nc = dC
    nr = dR
    SELECT CASE dDir
        CASE DNORTH: nr = nr - 1
        CASE DEAST: nc = nc + 1
        CASE DSOUTH: nr = nr + 1
        CASE DWEST: nc = nc - 1
    END SELECT
    IF dGrow > 0 THEN dGrow = dGrow - 1 ELSE RemoveTail
    t = grid(nc, nr)
    IF t = TROCK OR t = TCABLE THEN
        Advance% = 2
        EXIT FUNCTION
    END IF
    oldHead = qHead
    qHead = (qHead + 1) MOD MAXCAB
    qLen = qLen + 1
    cabC(qHead) = nc
    cabR(qHead) = nr
    cabN(qHead) = segNo
    segNo = segNo + 1
    grid(nc, nr) = TCABLE
    dC = nc
    dR = nr
    DrawCable oldHead
    DrawDrone dC, dR, dDir, tickN
    IF t = TORE THEN
        oreLeft = oreLeft - 1
        oreC = -1
        Collect 10 * level, 3
        Jingle 1, quota - oreLeft
        IF oreLeft = 0 THEN Advance% = 1: EXIT FUNCTION
        SpawnOre
        IF gemT = 0 AND RND < .3 THEN SpawnGem
        Mark "pickup"
    ELSEIF t = TGEM THEN
        Collect 50, 6
        gemC = -1
        gemT = 0
        Jingle 2, 0
        Mark "gem"
    END IF
    Advance% = 0
END FUNCTION

SUB Collect (pts AS INTEGER, growth AS INTEGER)
    dGrow = dGrow + growth
    AddScore pts
    DrawHud
END SUB

' An extra battery cell for every 500 points
SUB AddScore (pts AS INTEGER)
    score = score + pts
    IF score >= nextExtra THEN
        nextExtra = nextExtra + 500
        IF lives < 5 THEN lives = lives + 1
        Jingle 5, 0
        Mark "extra"
    END IF
END SUB

' ---------------------------------------------------------------- endings

SUB ClearAnim (bonus AS INTEGER)
    DIM i AS INTEGER
    VIEW SCREEN (0, OY)-(319, 191)
    FOR i = 0 TO 10
        LINE (i * 16, OY)-(i * 16 + 7, 191), CPULSE, BF
        Glow i * 2
        Pace 30
    NEXT
    VIEW
    Panel 56, 72, 263, 120
    COLOR CGOLD, CVOID
    LOCATE 11, 12
    PRINT "CHAMBER CLEARED";
    COLOR CTEXT, CVOID
    LOCATE 13, 10
    PRINT USING "BONUS ####   CELLS #"; bonus; lives;
    DrawHud
    Jingle 3, 0
    Mark "clear"
    FOR i = 1 TO 20
        Pace 20
    NEXT
END SUB

SUB CrashAnim
    DIM hx AS INTEGER, hy AS INTEGER, rad AS INTEGER, a AS INTEGER
    hx = dC * 8 + 4
    hy = OY + dR * 8 + 4
    Mark "crash"
    Thud
    VIEW SCREEN (0, OY)-(319, 191)
    FOR rad = 2 TO 26 STEP 3
        CIRCLE (hx, hy), rad, CWARN
        IF rad > 5 THEN CIRCLE (hx, hy), rad - 4, CGOLD
        FOR a = 0 TO 3
            PSET (hx + rad * (a - 1), hy - rad * (2 - a) \ 2), CWHITE
            PRESET (hx - rad * (a - 2), hy + rad * (a - 1) \ 2)
        NEXT
        Pal CFLOOR, 5 + rad, 10, 13
        Pace 30
    NEXT
    Pal CFLOOR, 5, 10, 13
    VIEW
    Mark "crashed"
    Footer "CELL LOST"
    FOR a = 1 TO 12
        Pace 20
    NEXT
END SUB

FUNCTION GameOver%
    DIM k AS STRING
    IF score > hiScore THEN hiScore = score
    CLS
    BigText "GAME OVER", 20, 40, 3
    COLOR CTEXT, CVOID
    LOCATE 11, 10
    PRINT USING "FINAL SCORE ######"; score;
    LOCATE 13, 10
    PRINT USING "DEPTH REACHED ##"; level;
    LOCATE 15, 10
    PRINT USING "BEST SCORE ######"; hiScore;
    LOCATE 19, 8
    PRINT "ENTER dive again   ESC title";
    Jingle 4, 0
    Mark "over"
    DO
        k = ReadKey$
        Pace 30
    LOOP UNTIL k = "ENTER" OR k = "ESC"
    GameOver% = (k = "ENTER")
END FUNCTION
