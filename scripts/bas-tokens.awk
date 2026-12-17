# The tokens of a BASIC source, one per line, upper case, as scripts/coverage.sh
# counts them: outside strings and comments (a metacommand in a comment,
# '$INCLUDE, counts), names may hold . and a final $ or ?; a line's tokens end
# after REM (unless a metacommand follows it) and after DATA, so comments and
# DATA items are not counted. Used by scripts/coverage.sh and
# scripts/oracle-programs.sh --keywords.
{
    sub(/\r$/, "")
    line = toupper($0)
    out = ""
    instr = 0
    n = length(line)
    for (i = 1; i <= n; i++) {
        c = substr(line, i, 1)
        if (instr) { if (c == "\"") instr = 0; continue }
        if (c == "\"") { instr = 1; out = out " "; continue }
        if (c == "\047") {
            rest = substr(line, i + 1)
            if (rest ~ /^[ \t]*\$/) out = out " " rest
            break
        }
        out = out c
    }
    gsub(/[^A-Z0-9_$?.]/, " ", out)
    nf = split(out, t, " ")
    for (j = 1; j <= nf; j++) {
        if (t[j] == "REM") {
            if (j < nf && substr(t[j + 1], 1, 1) != "$") { print "REM"; break }
        }
        print t[j]
        if (t[j] == "DATA") break
    }
}
