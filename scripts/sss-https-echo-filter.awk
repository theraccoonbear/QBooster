# Drops, from the probe's output, the body and header lines of every case whose
# label names /echo (scripts/sss-https-host-test.sh, ADR-1465): those show the
# request as the HTTP backend wrote it, which differs between libcurl and WinHTTP.
# With -v keep=1 it prints only those lines.
/^--- / { echo = ($0 ~ /\/echo/) }
{
    if (echo && ($0 ~ /^(body|hdrs)/)) {
        if (keep) print
    } else if (!keep) {
        print
    }
}
