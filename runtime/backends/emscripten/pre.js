// Linked into every make TARGET=wasm program with --pre-js (#64).
//
// NODERAWFS opens every file as seekable, so a write to a pipe opened by
// name (OPEN "/dev/stdout" when stdout is a pipe, `win_noconsole`) is a
// positioned write, which fails with ESPIPE, and in append mode it seeks
// first. A stream on a FIFO, socket or character device is made
// non-seekable here, as the C library's own write() would treat it.
Module['preRun'] = [].concat(Module['preRun'] || [], () => {
  var create = FS.createStream;
  FS.createStream = (stream, fd) => {
    var s = create(stream, fd);
    if (s.nfd !== undefined && !stream.stream_ops) {
      var st = require('node:fs').fstatSync(s.nfd);
      if (st.isFIFO() || st.isSocket() || st.isCharacterDevice())
        s.seekable = false;
    }
    return s;
  };
});
