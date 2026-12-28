// For the trial only: put before the page's copy of tools/web-run/program.js by scripts/ide-in-page.sh, which has it
// call this for SHELL. The IDE asks where it is before it shows its window (docs/adr/1711-*.md); all other
// commands fail, since a program's frame has no compiler.
window.trialShell = function (line) {
  var m = /^\s*pwd\s*>\s*(?:"([^"]*)"|'([^']*)'|(\S+))/.exec(line);
  if (!m)
    return 1;
  FS.writeFile(m[1] || m[2] || m[3], FS.cwd() + '\n');
  return 0;
};
