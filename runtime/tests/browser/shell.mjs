// The function that serves the SHELL of shell.bas in the browser (docs/adr/1711-*.md): "exit N" and
// "echo WORD > FILE", at once, or later after "sleep S; ". FS is the program's file system.
export function shell(command, nowait) {
  const [, seconds, status, word, file] = /^(?:sleep ([\d.]+); )?(?:exit (\d+)|echo (\w+) > (\S+))$/.exec(command);
  const end = () => {
    if (file)
      FS.writeFile(file, word + '\n');
    return Number(status ?? 0);
  };
  if (nowait !== (word === 'three'))
    throw new Error('nowait is ' + nowait + ' for ' + command);
  return seconds ? new Promise((done) => setTimeout(() => done(end()), 1000 * seconds)) : end();
}
