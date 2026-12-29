#!/usr/bin/env bash
# Checks that nothing keeps or publishes the page that compiles BASIC, its compiler and its kit
# (docs/adr/1731-*.md), or the QB64-PE IDE built for a page, its source, C, logs and screenshots
# (docs/adr/1711-*.md), but in the one approved way (docs/adr/1767-*.md): scripts/web-ide-publish.sh takes the
# approved files into build/web-apps/ide, the job web-ide keeps that as the artifact web-app-ide for the job
# site, and scripts/web-ide-check.sh checks each of them in the site. Run by make test; no network.
#
# usage: scripts/web-unpublished-test.sh
#
#   1. The names web-run, web-kit, web-clang and web-ide (the directories under build/, the jobs, the scripts), and
#      web-apps/ide and web-app-ide, may stand only in the lines and files of ALLOWED below. Every line of every text file in .github,
#      scripts/, tools/, apps/ and runtime/ and of the Makefile is read, except those that begin as a
#      comment (#, //, /* or an asterisk and a space): so an upload, a deploy or a copy that
#      names one of the directories is found in whatever form it is written.
#      What is published of the IDE is uploaded once: a second line with its path is found too.
#   2. A path in .github that takes them in without the name is found too: build, build/*, build/web*, an
#      expression in place of a part of the name, and a value that is the whole checkout. In the scripts
#      and the Makefile, where build/ itself is used everywhere, only patterns such as build/web* are.
#   3. Git tracks nothing of them, and no file of the IDE's source.
#
# Not found: a name that a script puts together from variables, a copy made by an allowed script itself
# (a change there needs a look in review), and a program that is told to take build/ as a whole outside
# .github. For the site, scripts/apps-check.sh --site then checks the finished files themselves.
set -uo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
mkdir -p "$ROOT/build" || exit 2
T=$(mktemp -d "$ROOT/build/web-unpublished-test.XXXXXX") || exit 2
trap 'rm -rf "$T"' EXIT

NAMES=':(.*[^A-Za-z0-9])?(web-(run|kit|clang|ide)|web-apps?[/-]ide)([^A-Za-z0-9]|$)'
# a FILE:LINE with one of the names, and those that may have one: FILE:LINE as extended regular
# expressions for all of it, LINE without the spaces around it
ALLOWED='\.github/workflows/ci\.yml:(web-(run|kit|ide):|- web-(run|kit|ide)|web-(run|kit|ide)=\$\{\{ needs\.web-(run|kit|ide)\.result \}\})
\.github/workflows/ci\.yml:if: \$\{\{ !contains\(fromJSON\(needs\.changes\.outputs\.reuse\), '"'"'web-(run|kit)'"'"'\) \}\}
scripts/ci-reuse-test\.sh:(web-(run|kit|ide)\|success|SITE="[a-z -]*")
\.github/workflows/ci\.yml:- run: scripts/dev\.sh make TARGET=wasm web-(run|kit|ide)-test
\.github/workflows/ci\.yml:- run: scripts/fetch-web-clang\.sh
\.github/workflows/ci\.yml:- run: scripts/dev\.sh scripts/web-ide-publish\.sh
scripts/apps-check\.sh:(\[ -z "\$ide" \] \|\| "\$ROOT/scripts/web-ide-check\.sh" "\$SITE" \|\| exit 1|! LC_ALL=C grep -qaF '"'"'web-ide: this is the QB64-PE IDE'"'"' "\$f" \|\| die "[^"]*")
scripts/web-site-test\.sh:if timeout 2400 scripts/web-ide-site-test\.sh "\$CHROME" "\$ROOT/build/site" "\$OUT/ide" </dev/null; then [^&|]*
apps/ide/index\.html:scripts/web-ide-publish\.sh puts in what stands between @ signs\. -->
\.github/workflows/ci\.yml:(name: web-app-ide|path: build/web-apps/ide/|needs: \[sss-web-ref, sss-web-reusable, web-apps, web-ide\])
Makefile:(\.PHONY: [a-zA-Z0-9 -]*|web-(run|kit|ide)(-test)?:|\$\(error make web-(run|kit|ide)[^&|;]*(; scripts/web-(run|ide)\.sh builds and serves it\))?)
Makefile:scripts/web-(run --build-only|(run|kit|ide)(-test)?\.sh|(run|ide)\.sh --build-only)
scripts/(fetch-web-clang|web-(run|kit|ide)(-test)?|web-run-pages-test|web-ide-(script-test|stage|publish|publish-test|check|site-test)|web-unpublished-test)\.sh:.*
scripts/web-(kit|kit-test|run-test|ide-test|ide-source)\.mjs:.*
tools/web-ide/[a-z0-9.-]*:.*
tools/web-run/[a-z.]*:.*'
FILES=(build/web-run-pages/page/index.html build/web-run-pages/page/clang/llvm.core.wasm build/web-run-pages/page/kit/lib/libqbrt.a build/web-kit/lib/libqbrt.a
    build/web-kit-test/strings.kit/jspi/strings.wasm build/web-clang/llvm.core.wasm build/web-clang/clang.mjs
    build/web-ide/page/index.html build/web-ide/page/jspi/qb64pe.data build/web-ide/page/jspi/qb64pe.wasm build/web-ide/tree/source/qb64pe.bas
    build/web-ide/stage/internal/temp/web-ide.txt build/web-ide-test.x/server.txt)

lines() { # PATH...: FILE:LINE of each line that is no comment, without the spaces around it
    [ $# -gt 0 ] || return 0
    # grep -I: a file with binary data has no line that matches
    find "$@" -type f -exec grep -lI '' {} + | tr '\n' '\0' | xargs -0 awk '
        { sub(/^[ \t]+/, ""); sub(/[ \t\r]+$/, "") }
        /^(#|\/\/|\* |\/\*)/ || !NF { next }
        { f = FILENAME; sub(/^\.\//, "", f); print f ":" $0 }
    '
}
takes() { # stdin: FILE:LINE; prints those with a path that takes in one of FILES. $1: all, or patterns only
    # words, with an expression as * and the checkout's own path taken off
    awk -v all="$1" '
        { file = $0; sub(/:.*/, "", file); line = substr($0, length(file) + 2); text = line
          if (line ~ /cron:/) next
          gsub(/\$\{\{ *github\.workspace *\}\}/, ".", line); gsub(/\$\{\{[^}]*\}\}/, "*", line)
          # the whole checkout, or anything, as the value of a path
          if (all == "all" && (line ~ /(path|dir|folder|directory|files?)["\047]?: *["\047]?(\.|\.\/|\*+|\.?\/?\*\*\/\*)["\047]?( *[,}]|$)/ || line ~ /^(- )?["\047]?(\.|\.\/|\*+|\*\*\/\*)["\047]?$/))
              print file "\t" "build" "\t" text
          # words that are a path only there: the value of a path, a word alone in a list, a copy
          whole = line ~ /(path|dir|folder|directory|files?)["\047]?: / || line ~ /^(- )?[^ :]+$/ || line ~ /(^|[^A-Za-z0-9_-])(cp|mv|tar|zip|rsync) /
          gsub(/\$\{?(ROOT|GITHUB_WORKSPACE|PWD)\}?"?\//, "", line)
          n = split(line, w, /[ \t"\047,{}()<>=;|&]+/)
          for (i = 1; i <= n; i++) {
              p = w[i]; sub(/:$/, "", p); gsub(/^(\.\/)+/, "", p); sub(/\/+$/, "", p)
              if (p ~ /^!/ || p ~ /^\**$/ || (all != "all" && p !~ /[*?\[]/)) continue
              if (p ~ /^build[\/*?\[]/ || w[i] ~ /^(\.\/)*build\/$/ || (all == "all" && whole && p ~ /^(build$|b?[*?\[])/)) print file "\t" p "\t" text
          } }
    ' | while IFS=$'\t' read -r f p text; do
        for file in "${FILES[@]}"; do
            # shellcheck disable=SC2053
            if [[ $file == $p || $file == $p/* ]]; then
                echo "$f: $p takes in $file: ${text:0:160}"
                break
            fi
        done
    done
}
scan() { # DIR: what is wrong in the tree at DIR
    (
        cd "$1" || exit 2
        dirs=()
        for d in .github Makefile scripts tools apps runtime; do [ ! -e "$d" ] || dirs+=("./$d"); done
        lines "${dirs[@]}" >"$T/lines"
        grep -E "$NAMES" "$T/lines" | grep -vxE "$ALLOWED" | sed 's/^/not allowed to name them: /'
        # one artifact takes what is published of the IDE
        grep -E '^\.github/[^:]*:(name: web-app-ide|path: build/web-apps/ide/|- run: scripts/dev\.sh scripts/web-ide-publish\.sh)$' "$T/lines" | sort | uniq -d | sed 's/^/more than once: /'
        grep '^\.github/' "$T/lines" | takes all
        grep -v '^\.github/' "$T/lines" | grep -vxE "$ALLOWED" | takes patterns
    )
}

fail=0
ok() { # NAME STATUS
    if [ "$2" -eq 0 ]; then echo "ok   $1"; else echo "FAIL $1"; fail=$((fail + 1)); fi
}

scan "$ROOT" >"$T/found"
head -n 20 "$T/found"
[ ! -s "$T/found" ]
ok "nothing here names them or takes them in" $?
n=$(grep -c '^\.github/' "$T/lines") m=$(grep -cE "$NAMES" "$T/lines")
[ "$n" -gt 1000 ] && [ "$m" -gt 50 ]
ok "the files are read ($n lines of .github, $m with one of the names)" $?

plant() { # NAME FILE TEXT: a tree with TEXT in FILE must be found
    rm -rf "$T/w" && mkdir -p "$(dirname "$T/w/$2")" || exit 2
    printf '%s\n' "$3" >"$T/w/$2"
    [ -n "$(scan "$T/w")" ]
    ok "found: $1" $?
}
W=.github/workflows/ci.yml
for p in build/web-run/ build/web-kit build/web-ide build/web-ide/page/ 'build/web-i*' 'build/web-clang/*.wasm' build/web-run-pages/page build build/ 'build/*' 'build/web*/' . '*' './build/web-run' \
    '"build/web-run"' '${{ github.workspace }}/build/web-kit/' '${{ github.workspace }}' 'build/web-${{ matrix.x }}/' 'build/${{ matrix.x }}'; do
    plant "path: $p" "$W" "      path: $p"
    plant "a list with $p" "$W" "      path: |
        build/other/
        $p"
done
plant "an inline map" "$W" '      - { uses: x, with: { name: x, path: build/web-run } }'
plant "an inline map with a pattern" "$W" '        with: { name: x, path: build/web* }'
plant "an inline map with the checkout" "$W" '        with: {name: x, path: .}'
plant "publish_dir" "$W" '          publish_dir: build/web-run'
plant "publish_dir with a pattern" "$W" '          publish_dir: build/${{ inputs.dir }}'
plant "a copy in a run line" "$W" '      - run: cp -r build/web-run build/site/run'
plant "a copy of a pattern in a run line" "$W" '      - run: cp -r build/web-r* site/'
plant "an archive in a run line" "$W" '      - run: tar czf x.tgz build'
plant "an allowed line with more on it" "$W" '      - run: scripts/dev.sh make TARGET=wasm web-run-test && mv build/web-run-test site'
plant "an action" .github/actions/x/action.yml '    - run: mv build/web-kit x'
plant "a script that copies one" scripts/x.sh 'cp -r "$ROOT/build/web-run" "$ROOT/build/site/run"'
plant "a script that copies one by a variable" scripts/x.sh 'KIT=$ROOT/build/web-kit'
plant "a script that copies the IDE's page" scripts/x.sh 'cp -r "$ROOT/build/web-ide/page" "$ROOT/build/site/ide"'
plant "a screenshot of the IDE" "$W" '          path: build/web-ide-test/*.png'
plant "an allowed IDE line with more on it" "$W" '      - run: scripts/dev.sh make TARGET=wasm web-ide-test && mv build/web-ide site'
plant "what is published of the IDE, in another workflow" .github/workflows/release.yml '          path: build/web-apps/ide/'
plant "its artifact in another workflow" .github/workflows/release.yml '          name: web-app-ide'
plant "a second artifact of it" "$W" '          name: web-app-ide
          path: build/web-apps/ide/
          name: other
          path: build/web-apps/ide/'
plant "its artifact by another path" "$W" '          path: build/web-apps/ide/ide'
plant "the publish script with another output" "$W" '      - run: scripts/dev.sh scripts/web-ide-publish.sh dist'
plant "the publish script with more on it" "$W" '      - run: scripts/dev.sh scripts/web-ide-publish.sh && cp -r build/web-apps/ide dist'
plant "a script that copies what is published of the IDE" scripts/x.sh 'cp -r "$ROOT/build/web-apps/ide" dist'
plant "a script that publishes the IDE" scripts/x.sh 'scripts/web-ide-publish.sh dist'
plant "a script that copies a pattern" scripts/x.sh 'cp -r "$ROOT"/build/web* site/'
plant "a script that copies all" scripts/x.sh 'cp -r build/* site/'
plant "a node script" scripts/x.mjs "cpSync('build/web-clang', 'site');"
plant "a script without a suffix" scripts/x 'cp -r build/web-clang site'
plant "a file of an unknown kind" tools/x.tcl 'file copy build/web-run site'
plant "a C file" tools/x.c 'system("cp -r build/web-kit site");'
plant "a name with a space" "tools/a b.txt" 'build/web-clang'
plant "the Makefile" Makefile '	cp -r build/web-run site'
plant "an allowed target with more on it" Makefile '	scripts/web-run.sh --build-only && cp -r build/web-run site'

rm -rf "$T/w" && mkdir -p "$T/w/.github/workflows" "$T/w/scripts" || exit 2
cat >"$T/w/$W" <<'EOF'
# build/web-run in a comment
  web-run:
      - run: scripts/dev.sh make TARGET=wasm web-run-test
      - run: scripts/dev.sh scripts/web-ide-publish.sh
          name: web-app-ide
          path: build/web-apps/ide/
      - uses: x
        with: { name: web, path: build/web/ }
        path: |
          build/web-test/*.png
          build/web-apps/${{ matrix.app }}/
          publish_dir: site
    - cron: '0 3 * * *'
EOF
printf 'mkdir -p "$ROOT/build"\nrm -f build/obj/*.o\nscripts/web-runtime-link.sh\n' >"$T/w/scripts/x.sh"
scan "$T/w" >"$T/found"
head -n 5 "$T/found"
[ ! -s "$T/found" ]
ok "other paths are not found" $?

if git -C "$ROOT" rev-parse --git-dir >/dev/null 2>&1; then
    tracked=$(git -C "$ROOT" ls-files -- 'build/*' '*.wasm' '*.tgz' '*.stub')
    [ -z "$tracked" ]
    ok "none is tracked by git ${tracked:0:200}" $?
    tracked=$(git -C "$ROOT" ls-files | grep -iE '(^|/)(qb64pe|ide_methods|ide_global|wiki_methods|cfg_methods|const_eval)\.(bas|bi|bm)$')
    [ -z "$tracked" ]
    ok "no file of the IDE's source is tracked by git ${tracked:0:200}" $?
fi

[ "$fail" -eq 0 ] || { echo "web-unpublished-test: $fail failed" >&2; exit 1; }
echo "web-unpublished-test: ok"
