#!/usr/bin/env bash
# Check the floating-point instructions of objects built for the PS Vita
# (docs/adr/1430-*.md): QBooster's code must compute in the scalar VFP unit,
# which is IEEE, and never in NEON, which flushes subnormals to zero.
#
# usage: scripts/vita-fp-check.sh OBJDUMP FILE...
#
# Fails when a FILE's disassembly holds
#   - a fused multiply-add (vfma, vfms, vfnma, vfnms: VFPv4, which the Vita's
#     VFPv3 lacks; the check keeps a flag change from adding them), or
#   - NEON floating-point arithmetic: an instruction on .f32 or .f16 elements
#     whose registers are all d or q registers (scalar VFP single precision
#     names s registers), other than vmov and the conversion of integers
#     (vcvt.f32.s32 and vcvt.f32.u32 with no fraction bits: its result is never
#     subnormal or a NaN, and NEON rounds it to nearest, as the VFP does in its
#     default mode, so it is the VFP's result; GCC's vectoriser emits it);
# or when it holds no scalar double-precision arithmetic (vadd, vsub, vmul or
# vdiv .f64), so that the check is not vacuous. Prints what it found.
set -uo pipefail

[ $# -ge 2 ] || { echo "usage: vita-fp-check.sh OBJDUMP FILE..." >&2; exit 2; }
objdump=$1
shift
status=0
for f in "$@"; do
    dis=$("$objdump" -d "$f") || { echo "vita-fp-check: objdump failed on $f" >&2; exit 2; }
    found=$(awk -F'\t' '
        NF >= 3 {
            op = $3; sub(/[ \t].*/, "", op); args = $4
            if (op ~ /^vf(n)?m[as]($|\.)/) { fused++; if (ex == "") ex = $0 }
            intconv = op ~ /^vcvt\.f32\.[su]32$/ && args !~ /#/
            if (op ~ /\.f(32|16)/ && op !~ /\.f64/ && op !~ /^vmov/ && !intconv && args ~ /(^|[^a-z])[dq][0-9]/ && args !~ /(^|[^a-z])s[0-9]/) {
                neon++; if (ex == "") ex = $0
            }
            if (op ~ /^v(add|sub|mul|div)\.f64$/) scalar++
        }
        END { printf "%d %d %d\t%s\n", fused, neon, scalar, ex }' <<<"$dis")
    read -r fused neon scalar <<<"${found%%$'\t'*}"
    echo "vita-fp-check: $f: $fused fused multiply-add, $neon NEON float, $scalar scalar double arithmetic instructions"
    if [ "$fused" != 0 ] || [ "$neon" != 0 ]; then
        echo "vita-fp-check: first: ${found#*$'\t'}" >&2
        status=1
    fi
    [ "$scalar" != 0 ] || { echo "vita-fp-check: $f has no scalar double arithmetic: the check proves nothing" >&2; status=1; }
done
exit $status
