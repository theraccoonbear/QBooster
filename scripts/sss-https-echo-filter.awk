# Drops, from the probe's output, the body and header lines of every case whose
# label names /echo (scripts/sss-https-host-test.sh, ADR-1465): those show the
# request as the HTTP backend wrote it, which differs between libcurl and WinHTTP.
# With -v keep=1 it prints only those lines.
# With -v sort=1 the header lines of every other case are put in alphabetical
# order after the status line: WinHTTP hands over a response's headers in its own
# order (Connection, then the framing headers, then the rest), not the order the
# server sent them, and no WinHTTP call gives the received order.

# "hdrs [STATUS<13><10>NAME: VALUE<13><10>...<13><10><13><10>]" with the lines sorted.
function sorted_hdrs(line,    s, n, parts, i, j, t, out) {
    if (line !~ /^hdrs \[.*<13><10><13><10>\]$/)
        return line
    s = substr(line, 7, length(line) - 7)
    n = split(s, parts, "<13><10>")
    for (i = 3; i <= n - 2; i++) {
        t = parts[i]
        for (j = i - 1; j >= 2 && parts[j] > t; j--)
            parts[j + 1] = parts[j]
        parts[j + 1] = t
    }
    out = parts[1]
    for (i = 2; i <= n - 2; i++)
        out = out "<13><10>" parts[i]
    return "hdrs [" out "<13><10><13><10>]"
}

/^--- / { echo = ($0 ~ /\/echo/) }
{
    if (echo && ($0 ~ /^(body|hdrs)/)) {
        if (keep) print
    } else if (!keep) {
        if (sort && $0 ~ /^hdrs \[/)
            print sorted_hdrs($0)
        else
            print
    }
}
