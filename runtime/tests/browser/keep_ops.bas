' browser: does what lines in the file /tmp/ops say, one operation each, until the page is closed (scripts/web-test-ops.mjs, docs/adr/1067-*.md): "w|FILE|TEXT" writes a file, "n|OLD|NEW" is NAME, "k|FILE" KILL, "d|FOLDER" MKDIR, "x|FOLDER" RMDIR, "y|MS" _DELAY, "l|FOLDER/*" lists files with _FILES$; /tmp/out gets the list, and /tmp/ops goes when all is done
$CONSOLE:ONLY
DIM SHARED e AS INTEGER
DIM l$, a$, b$, i AS LONG
ON ERROR GOTO bad
DO
    DO UNTIL _FILEEXISTS("/tmp/ops"): _LIMIT 500: LOOP
    OPEN "/tmp/ops" FOR INPUT AS #1
    OPEN "/tmp/out" FOR OUTPUT AS #2
    DO UNTIL EOF(1)
        LINE INPUT #1, l$
        a$ = MID$(l$, 3): b$ = ""
        i = INSTR(a$, "|")
        IF i THEN b$ = MID$(a$, i + 1): a$ = LEFT$(a$, i - 1)
        e = 0
        SELECT CASE LEFT$(l$, 1)
            CASE "w": OPEN a$ FOR OUTPUT AS #3: IF e = 0 THEN PRINT #3, b$;: CLOSE #3
            CASE "n": NAME a$ AS b$
            CASE "k": KILL a$
            CASE "d": MKDIR a$
            CASE "x": RMDIR a$
            CASE "y": _DELAY VAL(a$) / 1000
            CASE "l"
                b$ = _FILES$(a$)
                DO WHILE b$ <> "": PRINT #2, b$: b$ = _FILES$: LOOP
        END SELECT
    LOOP
    CLOSE
    KILL "/tmp/ops"
LOOP
bad:
e = ERR
RESUME NEXT
