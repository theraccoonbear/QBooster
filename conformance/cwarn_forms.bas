' Probes: neighbours of cwarn_const: every relational operator against out-of-range constants on either side, self-comparison of each type, constant arithmetic that wraps, constant stores into each integer type
$CONSOLE:ONLY
DIM i AS INTEGER, l AS LONG, q AS _INTEGER64, s AS SINGLE, d AS DOUBLE, f AS _FLOAT
DIM ri AS INTEGER, rl AS LONG, rq AS _INTEGER64
i = -3: l = 70000: q = 5000000000: s = 1.5: d = 2.5: f = 3.5
PRINT i < 70000; i <= 70000; i > 70000; i >= 70000; i = 70000; i <> 70000
PRINT i < -70000; i <= -70000; i > -70000; i >= -70000; i = -70000; i <> -70000
PRINT 70000 < i; 70000 <= i; 70000 > i; 70000 >= i; 70000 = i; 70000 <> i
PRINT i < 32768; i > -32769; i = 32767; i = -32768
PRINT l < 3000000000; l <= 3000000000; l > 3000000000; l >= 3000000000; l = 3000000000; l <> 3000000000
PRINT l < -3000000000; l > -3000000000; l = -3000000000
PRINT 3000000000 < l; 3000000000 > l; -3000000000 = l
PRINT q < 9000000000; q > 9000000000; q = 5000000000
PRINT CINT(2.5) < 40000; CLNG(2.5) > 3000000000; LEN("ab") > 70000
PRINT i = i; i <> i; i < i; i <= i; i > i; i >= i
PRINT l = l; l <> l; l < l; l <= l; l > l; l >= l
PRINT q = q; q <> q; q < q; q <= q; q > q; q >= q
PRINT s = s; s <> s; s < s; s <= s; s > s; s >= s
PRINT d = d; d <> d; d < d; d <= d; d > d; d >= d
PRINT f = f; f <> f; f < f; f <= f; f > f; f >= f
PRINT (i + 1) = (i + 1); (l * 2) < (l * 2); (s + 1) >= (s + 1)
PRINT 65536 * 65536; 65536& * 65536&; 2147483647 + 1; -2147483647 - 2; 2147483647& * 3
PRINT 3000000000 * 3000000000; 9223372036854775807 + 1; -9223372036854775807 - 2
PRINT 2147483647 + 2147483647 + 2147483647; 100000 * 100000 * 100000
PRINT (65536 * 65536) + 1; (65536 * 65536) - 1; 1 + (65536 * 65536)
PRINT -(2147483647 + 1); -(-2147483647 - 1); NOT (2147483647 + 1)
PRINT 32767 + 1; 32767% + 1%; 200 * 200; 32768 * 2
PRINT (2147483647 + 1) \ 7; (2147483647 + 1) MOD 7; 65536 * 65536 AND 255
rl = 2147483648: PRINT rl
rl = 4294967295: PRINT rl
rl = -4294967297: PRINT rl
rl = 65536 * 65536: PRINT rl
rl = 100000 * 100000: PRINT rl
ri = 32768: PRINT ri
ri = 65535: PRINT ri
ri = -32769: PRINT ri
ri = 100000: PRINT ri
ri = 200 * 200: PRINT ri
ri = 70000 AND 65535: PRINT ri
ri = 70000 OR 1: PRINT ri
ri = NOT 70000: PRINT ri
rq = 9223372036854775807: rq = rq + 1: PRINT rq
rq = 3000000000 * 3000000000: PRINT rq
rq = 9223372036854775807 + 1: PRINT rq
l = 1000000000002 \ 3: PRINT l
l = -1000000000002 MOD 7: PRINT l
i = 7: i = 100000 - 30000: PRINT i
PRINT (-4294967298) <= 32767% * (65537& \ 7); 70000 > 200 * 200; 65536 * 65536 = 0; 3000000000 < 2 * 2
PRINT 1 < 2; 2147483647 + 1 < 0; 5 = 5
ri = -(FIX(-125) - 65538): PRINT ri
rl = FIX(-125) * 100000 * 100000: PRINT rl
PRINT FIX(-125) * 65538 * 65538; ABS(-70000) > 65536 * 65536
SYSTEM
