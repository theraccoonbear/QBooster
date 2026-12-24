# runtime/math: no functions

The generated C calls the host libm for SIN, COS, TAN, ATN, EXP, LOG, SQR, `^` (powl), `_ATAN2`, `_ASIN` and the other `_`-prefixed trigonometric and hyperbolic functions, as qb64pe's C++ does. ADR-1065 measured every target against x86-64 glibc and decided to keep it so: SSS's gameplay is identical on all of them, and a deterministic replacement is added here only for a function whose last bit a checked SSS output is shown to depend on.

Constraints that apply: compile with `-ffp-contract=off`, never `-ffast-math`; on 32-bit x86 use SSE2 (`-msse2 -mfpmath=sse`), not x87.
