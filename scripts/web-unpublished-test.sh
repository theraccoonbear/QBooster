#!/usr/bin/env bash
# Checks that nothing keeps or publishes the page that compiles BASIC, its compilers or its kit
# (docs/adr/1731-*.md), or the QB64-PE IDE built for a page, its source, C, logs and screenshots
# (docs/adr/1711-*.md), but in the one approved way (docs/adr/1767-*.md): scripts/web-ide-publish.sh takes the
# approved files into build/web-apps/ide, the job web-ide keeps that as the artifact web-app-ide for the jobs
# web-firefox, which only tests it (docs/adr/1811-*.md), and site, and scripts/web-ide-check.sh checks each of them in the site. Run by make test; no network.
#
# usage: scripts/web-unpublished-test.sh
#
#   1. The names web-run, web-kit, web-clang, web-llvm and web-ide (the directories under build/, the jobs, the
#      scripts), web-apps/ide and web-app-ide, and qb64pe-4.5.0 and qbrtOwnSource, the folder of the IDE's source in a
#      visitor's browser and the address it comes from (docs/adr/1929-*.md), may stand only in the lines and files of ALLOWED below.
#      Every line of every text file in .github, scripts/, tools/, apps/ and runtime/ and of the Makefile is read, except those that begin as a
#      comment (#, //, /* or an asterisk and a space): so an upload, a deploy or a copy that
#      names one of the directories is found in whatever form it is written.
#      What is published of the IDE is uploaded once: a second line with its path is found too.
#   2. A path in .github that takes them in without the name is found too: build, build/*, build/web*, an
#      expression in place of a part of the name, and a value that is the whole checkout. In the scripts
#      and the Makefile, where build/ itself is used everywhere, only patterns such as build/web* are.
#   3. The one action that keeps the compiler of scripts/web-llvm.sh, in the Actions cache, uses nothing but
#      actions/cache, and its workflow nothing but the checkout and actions of this repository: so no artifact
#      of its own. It is published as a part of the IDE only.
#   4. Git tracks nothing of them, and no file of the IDE's source, by its name or by its content.
#
# Not found: a name that a script puts together from variables, a copy made by an allowed script itself
# (a change there needs a look in review), and a program that is told to take build/ as a whole outside
# .github. For the site, scripts/apps-check.sh --site then checks the finished files themselves.
set -uo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
mkdir -p "$ROOT/build" || exit 2
T=$(mktemp -d "$ROOT/build/web-unpublished-test.XXXXXX") || exit 2
trap 'rm -rf "$T"' EXIT

NAMES=':(.*[^A-Za-z0-9])?(web-(run|kit|clang|llvm|ide)|web-apps?[/-]ide|qb64pe-4\.5\.0|qbrtOwnSource)([^A-Za-z0-9]|$)'
# a FILE:LINE with one of the names, and those that may have one: FILE:LINE as extended regular
# expressions for all of it, LINE without the spaces around it
ALLOWED='\.github/workflows/ci\.yml:(web-(run|kit|ide):|- web-(run|kit|ide)|web-(run|kit|ide)=\$\{\{ needs\.web-(run|kit|ide)\.result \}\})
\.github/workflows/ci\.yml:if: \$\{\{ !contains\(fromJSON\(needs\.changes\.outputs\.reuse\), '"'"'web-(run|kit)'"'"'\) \}\}
scripts/ci-reuse-test\.sh:(web-(run|kit|ide)\|success|SITE="[a-z -]*")
scripts/ci-short\.tsv:(area[[:space:]](light|page|ide)[[:space:]]\^[^[:space:]]*|job[[:space:]]web-(run|kit|ide)[[:space:]][a-z ]*)
scripts/ci-short-test\.sh:list=\$\(leave (scripts/web-kit\.sh|tools/web-ide/panel\.mjs)\) && runs [a-z -]* && left [a-z0-9-]*; check "[A-Za-z ,:]*" \$\?
scripts/ci-reuse-test\.sh:(\[ "\$\(steps web-ide\)" = "needs\.changes\.outputs\.mode != '"'"'reuse'"'"': scripts/dev\.sh make TARGET=wasm web-ide-test|needs\.changes\.outputs\.mode == '"'"'reuse'"'"': scripts/dev\.sh scripts/web-ide\.sh --build-only" \] && \[ "\$\(job web-ide \| grep -c [^&;>]*\)" -eq 2 \]|ok "ci\.yml: web-ide [A-Za-z ,]*" \$\?|job web-ide \| grep -qE [^&;>]* && job site \| grep -qE [^&;>]*)
\.github/workflows/ci\.yml:(- )?run: scripts/dev\.sh make TARGET=wasm web-(run|kit|ide)-test
\.github/workflows/ci\.yml:run: scripts/dev\.sh scripts/web-ide\.sh --build-only
\.github/workflows/(ci|web-llvm)\.yml:- run: scripts/fetch-web-clang\.sh
\.github/workflows/ci\.yml:- run: scripts/dev\.sh scripts/web-ide-publish\.sh
scripts/apps-check\.sh:(\[ -z "\$ide" \] \|\| "\$ROOT/scripts/web-ide-check\.sh" "\$SITE" \|\| exit 1|! LC_ALL=C grep -qaF '"'"'web-ide: this is the QB64-PE IDE'"'"' "\$f" \|\| die "[^"]*")
scripts/apps-check\.sh:source=\$\(find "\$SITE" (-path '"'"'\*qb64pe-4\.5\.0\*'"'"' \| head -n 1|-type f -exec "\$\{sums\[@\]\}" \{\} \+ \| grep -F "\$\(sed -n "[^"&;]*" "\$ROOT/tools/web-ide/own-files\.mjs"\)" \| cut -c 67- \| head -n 1)\)
scripts/web-site-test\.sh:if timeout 2400 scripts/web-ide-site-test\.sh "\$CHROME" "\$ROOT/build/site" "\$OUT/ide" </dev/null; then [^&|]*
apps/ide/index\.html:scripts/web-ide-publish\.sh puts in what stands between @ signs\. -->
\.github/workflows/ci\.yml:(name: web-app-ide|path: build/web-apps/ide/|needs: \[changes, sss-web-ref, sss-web-reusable, web-apps, web-ide\])
\.github/workflows/ci\.yml:(needs: \[changes, sss-web-reusable, web-ide\]|pattern: web-app-ide)
scripts/ci-reuse-test\.sh:(\[ "\$\(grep -B1 [^;>]* web-ide\]'"'"'\)" = "    needs: \[changes, sss-http\]" \] &&|job web-firefox \| grep -qxF [^&;>]* && \[\[ " \$SITE" = \*" web-ide "\* \]\]; ok "[A-Za-z :.-]*" \$\?)
scripts/web-firefox-test\.sh:(PAGE=\$ROOT/build/web-apps/web-app-ide|\[ -f "\$PAGE/page/index\.html" \] && \[ -d "\$PAGE/ide/v" \] \|\| die "[^"]*"|cp tools/web-run/\{index\.html,page\.mjs\} "\$T/site/\$run/" \|\| exit 2|timeout (1500 node scripts/web-ide-test|300 node scripts/web-run-test)\.mjs --firefox [^&|;>]*)
\.github/workflows/ci\.yml:run: scripts/dev\.sh scripts/web-run-test\.sh --compiler own
\.github/workflows/web-llvm\.yml:test: \[web-run-test\.sh --compiler own, web-kit-test\.sh --compiler own, web-llvm-test\.sh\]
\.github/workflows/ci\.yml:ABSENT: Our own Clang is neither in the Actions cache nor published, so only the interim compiler was tested here\. The workflow web-llvm and the job web-ide build it \(docs/adr/1728-\*\.md\)\.
\.github/workflows/(ci|web-llvm)\.yml:(- )?uses: \./\.github/actions/web-llvm
\.github/workflows/web-llvm\.yml:(name: web-llvm|- (\.github/workflows/web-llvm\.yml|\.github/actions/web-llvm/\*\*|scripts/web-(llvm|kit|run)\*|tools/web-(llvm|run)/\*\*)|group: web-llvm-\$\{\{ github\.ref \}\})
\.github/workflows/web-llvm\.yml:- run: scripts/web-llvm\.sh (fetch|verify|build (a|again))
\.github/workflows/web-llvm\.yml:(- id: result|run: echo "id=\$\(jq -r \.id build/web-llvm/manifest\.json\)" >> "\$GITHUB_OUTPUT")
\.github/workflows/web-llvm\.yml:- run: test "\$\(jq -r \.id build/web-llvm/manifest\.json\)" = "\$FIRST"
\.github/actions/web-llvm/action\.yml:(name: web-llvm|description: look .*|path: build/web-llvm|run: echo "key=\$\(scripts/web-llvm\.sh key\)" >> "\$GITHUB_OUTPUT"|run: scripts/web-llvm\.sh verify|run: scripts/fetch-web-llvm\.sh \$OR_BUILD && echo hit=true >> "\$GITHUB_OUTPUT" \|\| \[ \$\? -eq 3 \])
\.github/actions/web-llvm/action\.yml:(Look up, restore or save|Actions cache, under a key|comes from the browser IDE).*
Makefile:(\.PHONY: [a-zA-Z0-9 -]*|web-(run|kit|ide)(-test)?:|\$\(error make web-(run|kit|ide)[^&|;]*(; scripts/web-(run|ide)\.sh builds and serves it\))?)
Makefile:scripts/(fetch-web-llvm-test\.sh|web-(run --build-only|(run|kit|ide)(-test)?\.sh|(run|ide)\.sh --build-only|llvm-script-test\.sh|ide-unsaved-test\.sh))
scripts/(fetch-web-clang|fetch-web-llvm(-test)?|web-(run|kit|llvm|ide)(-test)?|web-run-pages-test|web-llvm-script-test|web-ide-(script-test|unsaved-test|stage|publish|publish-test|check|site-test)|web-unpublished-test)\.sh:.*
tools/web-llvm/(CMakeLists\.txt|main\.cpp):.*
scripts/web-(kit|kit-test|run-test|llvm-test|llvm-node|llvm-program|ide-test|ide-unsaved-test|ide-files-test|ide-help-test|ide-own-test|ide-panel-test|ide-self|ide-source)\.mjs:.*
tools/web-ide/[a-z0-9.-]*:.*
tools/web-run/[a-z.]*:.*'
# the lines that put the compiler in the Actions cache, which 3. looks at
CACHED='\.github/actions/web-llvm/action\.yml:path: build/web-llvm'
FILES=(build/web-run-pages/page/index.html build/web-run-pages/page/clang/llvm.core.wasm build/web-run-pages/page/kit/lib/libqbrt.a build/web-kit/lib/libqbrt.a
    build/web-kit-test/strings.kit/jspi/strings.wasm build/web-clang/llvm.core.wasm build/web-clang/clang.mjs
    build/web-llvm/clang.wasm build/web-llvm-work-a/program/bin/clang.wasm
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
        grep '^\.github/' "$T/lines" | grep -vxE "$CACHED" | takes all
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

cache_only() { # DIR: what the action and the workflow of the compiler use besides what they may
    grep -hE '^[[:space:]-]*uses:' "$1/.github/actions/web-llvm/action.yml" | grep -vE 'uses: actions/cache/(restore|save)@[0-9a-f]{40} # v[0-9.]+$'
    grep -hE '^[[:space:]-]*uses:' "$1/.github/workflows/web-llvm.yml" | grep -vE 'uses: (actions/checkout@[0-9a-f]{40} # v[0-9.]+|\./\.github/actions/(web-llvm|dev-image|sss))$'
}
[ -z "$(cache_only "$ROOT")" ]
ok "the compiler is kept in the Actions cache, and in no artifact of its own" $?
for f in .github/actions/web-llvm/action.yml .github/workflows/web-llvm.yml; do
    rm -rf "$T/w" && mkdir -p "$T/w/.github" && cp -r "$ROOT"/.github/{actions,workflows} "$T/w/.github/" || exit 2
    echo '    - uses: actions/upload-artifact@ea165f8d65b6e75b540449e92b4886f43607fa02 # v4' >>"$T/w/$f"
    [ -n "$(cache_only "$T/w")" ]
    ok "found: an upload in $f" $?
done

plant() { # NAME FILE TEXT: a tree with TEXT in FILE must be found
    rm -rf "$T/w" && mkdir -p "$(dirname "$T/w/$2")" || exit 2
    printf '%s\n' "$3" >"$T/w/$2"
    [ -n "$(scan "$T/w")" ]
    ok "found: $1" $?
}
W=.github/workflows/ci.yml
for p in build/web-run/ build/web-kit build/web-ide build/web-ide/page/ 'build/web-i*' 'build/web-clang/*.wasm' build/web-llvm build/web-llvm-work-a/ build/web-run-pages/page build build/ 'build/*' 'build/web*/' . '*' './build/web-run' \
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
plant "the compiler in another action" .github/actions/x/action.yml '        path: build/web-llvm'
plant "the compiler in another workflow" .github/workflows/nightly.yml '          path: build/web-llvm'
plant "a script that copies the compiler" scripts/x.sh 'cp "$ROOT"/build/web-llvm/clang.wasm site/'
plant "a script that fetches the compiler" scripts/x.sh 'scripts/fetch-web-llvm.sh && cp -r build dist'
plant "a workflow that fetches the compiler" .github/workflows/release.yml '      - run: scripts/fetch-web-llvm.sh'
plant "a script that copies one" scripts/x.sh 'cp -r "$ROOT/build/web-run" "$ROOT/build/site/run"'
plant "a script that copies one by a variable" scripts/x.sh 'KIT=$ROOT/build/web-kit'
plant "a script that copies the IDE's page" scripts/x.sh 'cp -r "$ROOT/build/web-ide/page" "$ROOT/build/site/ide"'
plant "a screenshot of the IDE" "$W" '          path: build/web-ide-test/*.png'
plant "an allowed IDE line with more on it" "$W" '      - run: scripts/dev.sh make TARGET=wasm web-ide-test && mv build/web-ide site'
plant "the build of the IDE with more on it" "$W" '        run: scripts/dev.sh scripts/web-ide.sh --build-only && mv build/web-ide site'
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
plant "a script that keeps the IDE's source from a browser" scripts/x.mjs "cpSync(profile + '/qb64pe-4.5.0/source', 'site');"
plant "its folder as an artifact" "$W" '          path: /tmp/qb64pe-4.5.0/'
plant "a script that fetches it from its address" scripts/x.mjs 'const from = window.qbrtOwnSource;'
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
    sed -n "s/^  '\(.*\)': \[[0-9]*, '\([0-9a-f]\{64\}\)'\],$/\2/p" "$ROOT/tools/web-ide/own-files.mjs" >"$T/sums"
    tracked=$(cd "$ROOT" && git ls-files -z | xargs -0 sha256sum 2>/dev/null | grep -F -f "$T/sums")
    [ "$(wc -l <"$T/sums")" -eq 40 ] && [ -z "$tracked" ]
    ok "nor by another name ${tracked:0:200}" $?
fi

[ "$fail" -eq 0 ] || { echo "web-unpublished-test: $fail failed" >&2; exit 1; }
echo "web-unpublished-test: ok"
