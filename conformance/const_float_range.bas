' CONST: a float beyond the double range reads back as INF above it and as zero below it; the C compilers must not warn about the literal
$CONSOLE:ONLY
CONST a = 1E400
CONST b = 1E-400
CONST c = -1E400
CONST d = -1E-400
CONST e = 1D400
CONST f = 1E308
CONST g = 1.7976931348623157E308
CONST h = 1.8E308
CONST i = 4.9E-324
CONST j = 1E-330
CONST k# = 1E400
CONST l# = 1E-400
CONST m# = -1E400
CONST n# = -1E-400
CONST o# = 1.8E308
CONST p! = 1E39
CONST q! = -1E39
CONST r! = 1E-50
CONST s! = -1E-50
CONST t! = 3.4028235E38
CONST u! = 3.4028236E38
CONST v! = 3.4028237E38
CONST w! = 1.4E-45
CONST x! = 7E-46
PRINT a; a / 3; c
PRINT b; b / 3; 1 / b
PRINT d; 1 / d
PRINT e
PRINT f; g; h; i; j
PRINT k#; l#; m#; n#; o#
PRINT 1 / l#; 1 / n#
PRINT p!; q!; r!; s!
PRINT t!; u!; v!; w!; x!
PRINT 1 / r!; 1 / s!
SYSTEM
