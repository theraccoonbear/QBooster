' CONST: a whole float without a suffix reads back from qb64pe's text as _INTEGER64, saturating at INT64_MAX/MIN; others stay DOUBLE
$CONSOLE:ONLY
CONST a = 1E18
CONST b = 3.0
CONST c = 9.3E18
CONST d = -1E18
CONST e = -9.3E18
CONST f = 1E19
CONST g = 0.5
CONST h = 10 / 2
CONST i = 1E18 * 5
CONST j = 3.0 + 1
CONST k = a * 10
CONST l = a + 0.5
CONST m = 7 / 2
CONST n = -0.0
CONST o = 4611686018427387904 * 2.0
CONST q = 12345678901234567890.0
CONST r = 1D18
DIM x AS SINGLE
PRINT a; a * 10; a / 3
PRINT b; b * 0.1; SQR(b * 0.1); b / 3
PRINT c; c * 10
PRINT d; d * 10
PRINT e; e - 1
PRINT f; f * 10; f / 3
PRINT g; g / 3
PRINT h; h * 3; h \ 2
PRINT i; i * 2
PRINT j; j * 0.1
PRINT k
PRINT l; l / 3
PRINT m; m * 3
PRINT n; 1 / n
PRINT o; o * 2
PRINT q; q * 2
PRINT r; r * 10
x = b
PRINT x
DIM arr(b) AS INTEGER
PRINT UBOUND(arr)
SELECT CASE 3
CASE b: PRINT "case b"
END SELECT
SYSTEM
