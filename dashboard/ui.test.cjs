const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { spawn } = require('node:child_process');
const { pathToFileURL } = require('node:url');

const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'dotfiles-dashboard-ui-'));
const dashboard = path.join(dir, 'dashboard');
const state = path.join(dir, 'state');
const cli = process.env.NBB_CLI;
assert.ok(cli, 'Run dashboard/test.cljs with nbb to supply the active nbb runtime');
fs.mkdirSync(dashboard);
const modules = path.join(dashboard, 'node_modules');
fs.symlinkSync(path.join(__dirname, 'node_modules'), modules, 'junction');
for (const name of ['main.cljs', 'core.cljs']) {
  fs.copyFileSync(path.join(__dirname, name), path.join(dashboard, name));
}
const windows = process.platform === 'win32';
const script = path.join(dir, windows ? 'sample script.bat' : 'sample script.sh');
fs.writeFileSync(script, windows
  ? '@echo off\r\necho stdout marker\r\necho arg: %~1\r\necho stderr marker 1>&2\r\nset /p answer=Child input: \r\necho received: %answer%\r\nexit /b 7\r\n'
  : 'echo "stdout marker"\necho "arg: $1"\necho "stderr marker" >&2\nprintf "Child input: "\nread -r answer\necho "received: $answer"\nexit 7\n');
const other = windows ? 'z other.bat' : 'z other.sh';
fs.writeFileSync(path.join(dir, other), windows ? '@exit /b 0\r\n' : 'exit 0\n');
fs.mkdirSync(path.join(dir, 'tools'));
const tool = windows ? 'tool.bat' : 'tool.sh';
fs.writeFileSync(path.join(dir, 'tools', tool), windows ? '@exit /b 0\r\n' : 'exit 0\n');
if (windows) {
  fs.mkdirSync(path.join(dir, 'linux', 'ubuntu'), { recursive: true });
  fs.mkdirSync(path.join(dir, 'linux', 'guix', 'wsl'), { recursive: true });
  fs.writeFileSync(path.join(dir, 'linux', 'ubuntu', 'setup.sh'), '');
  fs.writeFileSync(path.join(dir, 'linux', 'guix', 'wsl', 'build.ps1'), '');
}

// Emulate terminal key events without configuring the developer's machine.
const shim = path.join(dir, 'terminal.mjs');
fs.writeFileSync(shim, `
Object.defineProperty(process.stdin, 'isTTY', { value: true });
Object.defineProperty(process.stdout, 'isTTY', { value: true });
Object.defineProperty(process.stdout, 'columns', { value: 120, configurable: true });
Object.defineProperty(process.stdout, 'rows', { value: 30, configurable: true });
process.stdin.setRawMode = () => {};
process.argv = [process.execPath, ${JSON.stringify(cli)}, '--classpath',
  ${JSON.stringify(dir)}, ${JSON.stringify(path.join(dashboard, 'main.cljs'))}];
process.on('message', message => {
  if (message.type === 'key') process.stdin.push(message.text);
  else if (message.type === 'resize') {
    Object.defineProperty(process.stdout, 'columns', { value: message.columns, configurable: true });
    process.stdout.emit('resize');
  } else process.stdin.emit('data', Buffer.from(message.text + '\\n'));
});
await import(${JSON.stringify(pathToFileURL(cli).href)});
`);

async function run() {
  const child = spawn(process.execPath, [shim], {
    env: { ...process.env, DOTFILES_DASHBOARD_STATE: state, FORCE_COLOR: '1' },
    stdio: ['pipe', 'pipe', 'pipe', 'ipc'],
  });
  let output = '';
  let error = '';
  let closed = false;
  child.stdout.on('data', chunk => { output += chunk; });
  child.stderr.on('data', chunk => { error += chunk; });
  const completion = new Promise((resolve, reject) => {
    child.on('error', reject);
    child.on('close', code => { closed = true; resolve(code); });
  });
  async function waitFor(text, from = 0) {
    const deadline = Date.now() + 15000;
    while (!output.slice(from).includes(text)) {
      if (closed || Date.now() > deadline) {
        throw new Error(`Expected ${JSON.stringify(text)}. stdout: ${output}\nstderr: ${error}`);
      }
      await new Promise(resolve => setTimeout(resolve, 20));
    }
  }
  async function waitForPanelLayout(from, wide) {
    const deadline = Date.now() + 15000;
    while (!plain(output.slice(from)).split('\n').some(line =>
      line.includes('Scripts') && line.includes('Details') === wide)) {
      if (closed || Date.now() > deadline) {
        throw new Error(`Expected ${wide ? 'side-by-side' : 'stacked'} panels. stdout: ${output}\nstderr: ${error}`);
      }
      await new Promise(resolve => setTimeout(resolve, 20));
    }
  }
  const key = name => child.send({ type: 'key', text: {
    down: '\x1b[B', up: '\x1b[A', left: '\x1b[D', right: '\x1b[C', return: '\r', escape: '\x1b',
    o: 'o', h: 'h', q: 'q',
  }[name] });
  const line = text => child.send({ type: 'line', text });
  const plain = text => text.replace(/\x1b\[[0-?]*[ -/]*[@-~]/g, '');
  try {
    await waitFor('DOTFILES DASHBOARD');
    assert.match(output, /\x1b\[[0-9;]*m/, 'Ink should render colored text');
    assert.match(output, /[╭┌]/, 'Ink should render bordered panels');
    assert.equal(fs.existsSync(state), false, 'Startup must not create history or run scripts');
    let navigationStart = output.length;
    key('down');
    await waitFor(other, navigationStart);
    assert.match(plain(output.slice(navigationStart)), new RegExp(`> \\[unknown\\] ${other}`));
    navigationStart = output.length;
    key('up');
    await waitFor(path.basename(script), navigationStart);
    assert.ok(plain(output.slice(navigationStart)).includes(`> [unknown] ${path.basename(script)}`));
    navigationStart = output.length;
    child.send({ type: 'resize', columns: 70 });
    await waitForPanelLayout(navigationStart, false);
    navigationStart = output.length;
    child.send({ type: 'resize', columns: 120 });
    await waitForPanelLayout(navigationStart, true);
    key('return');
    await waitFor('Arguments as a JSON string array');
    line('[]');
    await waitFor('Type RUN');
    line('cancel');
    await waitFor('Press Enter to return');
    assert.equal(fs.existsSync(state), false, 'Cancellation must not execute or record a run');
    let from = output.length;
    line('');
    await waitFor('DOTFILES DASHBOARD', from);
    from = output.length;
    key('return');
    await waitFor('Arguments as a JSON string array', from);
    line('not json');
    await waitFor('ERROR:', from);
    assert.equal(fs.existsSync(state), false, 'Invalid arguments must not execute a script');
    from = output.length;
    key('return');
    await waitFor('Arguments as a JSON string array', from);
    line('["argument with spaces"]');
    await waitFor('Type RUN', from);
    line('RUN');
    await waitFor('Child input:', from);
    child.stdin.write('interactive answer\n');
    await waitFor('Press Enter to return', from);
    assert.match(output.slice(from), /stdout marker/);
    assert.match(output.slice(from), /arg: argument with spaces/);
    assert.match(output.slice(from), /received: interactive answer/);
    assert.match(error, /stderr marker/);
    assert.match(output.slice(from), /exit 7/);
    const logs = fs.readdirSync(state).filter(name => name.endsWith('.log'));
    assert.equal(logs.length, 1);
    const saved = fs.readFileSync(path.join(state, logs[0]), 'utf8');
    assert.match(saved, /stdout marker/);
    assert.match(saved, /stderr marker/);
    assert.match(saved, /Dashboard: exit 7/);
    from = output.length;
    line('');
    await waitFor('DOTFILES DASHBOARD', from);
    from = output.length;
    key('o');
    await waitFor('Saved output', from);
    assert.match(output.slice(from), /stderr marker/);
    key('escape');
    from = output.length;
    key('h');
    await waitFor('Run history', from);
    key('return');
    await waitFor('Saved output', from);
    key('escape');
    from = output.length;
    key('down');
    await waitFor(other, from);
    if (windows) {
      from = output.length;
      key('down');
      await waitFor('[+] linux/', from);
      assert.ok(plain(output.slice(from)).includes('> [+] linux/'));
      from = output.length;
      key('right');
      await waitFor('[+] guix/', from);
      assert.doesNotMatch(plain(output.slice(from)), /ubuntu/);
      from = output.length;
      key('down');
      await waitFor('[+] guix/', from);
      assert.ok(plain(output.slice(from)).includes('>   [+] guix/'));
      from = output.length;
      key('right');
      await waitFor('[+] wsl/', from);
      assert.doesNotMatch(plain(output.slice(from)), /ubuntu/);
      from = output.length;
      key('down');
      await waitFor('[+] wsl/', from);
      assert.ok(plain(output.slice(from)).includes('>     [+] wsl/'));
      from = output.length;
      key('right');
      await waitFor('Build Guix WSL image', from);
      assert.doesNotMatch(plain(output.slice(from)), /ubuntu/);
      from = output.length;
      key('left');
      await waitFor('[+] wsl/', from);
      from = output.length;
      key('left');
      await waitFor('[-] guix/', from);
      from = output.length;
      key('left');
      await waitFor('[+] guix/', from);
      from = output.length;
      key('left');
      await waitFor('[-] linux/', from);
      assert.ok(plain(output.slice(from)).includes('> [-] linux/'));
      from = output.length;
      key('left');
      await waitFor('[+] linux/', from);
    }
    from = output.length;
    key('down');
    await waitFor('[+] tools/', from);
    assert.ok(plain(output.slice(from)).includes('> [+] tools/'));
    from = output.length;
    key('return');
    await waitFor(`tools/${tool}`, from);
    assert.ok(plain(output.slice(from)).includes('> [-] tools/'));
    from = output.length;
    key('down');
    await waitFor(`tools/${tool}`, from);
    assert.ok(plain(output.slice(from)).includes(`>   [unknown] tools/${tool}`));
    from = output.length;
    key('left');
    await waitFor('[-] tools/', from);
    assert.ok(plain(output.slice(from)).includes('> [-] tools/'));
    from = output.length;
    key('left');
    await waitFor('[+] tools/', from);
    assert.ok(plain(output.slice(from)).includes('> [+] tools/'));
    assert.equal(fs.readdirSync(state).filter(name => name.endsWith('.log')).length, 1,
      'Opening and closing folders must not execute scripts');
    key('q');
    assert.equal(await completion, 0);
    console.log('UI integration passed: folder navigation, selection, cancellation, execution, output, history, quit.');
  } finally {
    if (!closed) {
      child.kill();
      await completion;
    }
  }
}

run().catch(error => {
  console.error(error);
  process.exitCode = 1;
}).finally(() => {
  fs.unlinkSync(modules);
  fs.rmSync(dir, { recursive: true, force: true });
});
