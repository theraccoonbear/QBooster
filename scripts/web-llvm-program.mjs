// A large BASIC program, made here, for the compilers in the page (scripts/web-llvm-test.mjs): its
// module-level code and its procedure "long" become functions of C as large as the largest two of the
// QB64-PE IDE (docs/adr/1731-*.md), by the bytes of C and by Clang's locals at -O0.
//
// usage: node scripts/web-llvm-program.mjs MODULE LONG     prints the program: so many blocks of statements in
//                                                          the module-level code and in "long"
// FOR loops are few on purpose: Clang's time grows with the square of their number in one function.
import { resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

const block = (i, p) => `t(${i % 90}) = t(${(i + 7) % 90}) * 3 + n + ${i}
IF t(${i % 90}) > 90000 OR n MOD ${i % 7 + 2} = 1 THEN
  t(${i % 90}) = t(${i % 90}) MOD 9973
  s$ = MID$(s$, 2, 30) + CHR$(65 + n MOD 26)
ELSEIF LEN(s$) > ${i % 40 + 5} THEN
  s$ = LEFT$(s$, ${i % 9 + 3}) + LTRIM$(STR$(t(${i % 90}) MOD 100))
ELSE
  s$ = s$ + "${'abcdefghij'[i % 10]}${i}"
END IF
IF s$ = "word${i}" OR LEFT$(s$, 3) = "abc" THEN s$ = "w" + RTRIM$(s$): n = n + 2
s$ = UCASE$(LEFT$(s$, ${i % 9 + 20})) + LTRIM$(STR$(n MOD 100)) + "${i}, a text of some length"
add n, s$, ${i}
${i % 12 ? '' : `FOR k = 1 TO ${i % 4 + 3}
  r(k).y = r(k).y / 2 + k * t(${(i + 1) % 90}) MOD 100: r(k).n = r(k).n + 1
NEXT
`}SELECT CASE (n + ${i}) MOD 5
  CASE 0: n = n + 1
  CASE 1, 2: n = n + LEN(s$)
  CASE ELSE: IF INSTR(s$, "${'ABCDEFGH'[i % 8]}") THEN GOTO ${p}${i}
END SELECT
n = (n + ASC(s$ + " ")) MOD 1000
${p}${i}:
`;
const blocks = (count, p) => Array.from({ length: count }, (_, i) => block(i, p)).join('');
const start = 'n = 1: s$ = "start"\n', sum = 'c = 0\nFOR k = 0 TO 99: c = (c * 31 + t(k)) MOD 1000003: NEXT\n';

export const program = (inModule, inLong) => `$CONSOLE:ONLY
DEFLNG A-Z
TYPE item
  n AS LONG
  y AS DOUBLE
END TYPE
DIM SHARED t(99), r(9) AS item
${start}${blocks(inModule, 'm')}${sum}PRINT "module"; n; c; r(1).n; s$
long
PRINT "end"
SYSTEM
SUB add (a, b$, c)
  a = (a + c + LEN(b$)) MOD 1000
END SUB
SUB long
${start}${blocks(inLong, 'l')}${sum}PRINT "long"; n; c; r(1).n; s$
END SUB
`;

// 2.5 MB and 1.35 MB of C, as those two of the IDE, with more locals than they have
export const LIKE_THE_IDE = [690, 320];

if (process.argv[1] && resolve(process.argv[1]) === fileURLToPath(import.meta.url))
  process.stdout.write(program(+process.argv[2], +process.argv[3]));
