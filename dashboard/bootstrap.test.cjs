const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { spawnSync } = require('node:child_process');

const bash = process.platform === 'win32'
  ? [
      path.join(process.env.ProgramFiles || 'C:\\Program Files', 'Git', 'bin', 'bash.exe'),
      path.join(os.homedir(), 'scoop', 'apps', 'git', 'current', 'bin', 'bash.exe'),
    ].find(file => fs.existsSync(file))
  : '/bin/bash';
assert.ok(bash, 'Bootstrap tests require Bash');

function check({ launch = 0, nbb = true, dependencies = true, install = 0, npm = true } = {}) {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'dotfiles-bootstrap-test-'));
  const repo = path.join(dir, 'repo with spaces');
  const bin = path.join(dir, 'bin');
  const trace = path.join(dir, 'nbb-calls.txt');
  const npmTrace = path.join(dir, 'npm-calls.txt');
  const posix = file => file.replaceAll('\\', '/')
    .replace(/^([A-Za-z]):\//, (_, drive) => `/${drive.toLowerCase()}/`);
  try {
    fs.mkdirSync(path.join(repo, 'dashboard'), { recursive: true });
    fs.mkdirSync(bin);
    fs.copyFileSync(path.join(__dirname, '..', 'bootstrap.sh'), path.join(repo, 'bootstrap.sh'));
    function stub(name, body) {
      fs.writeFileSync(path.join(bin, name), `#!/bin/bash\n${body}\n`, { mode: 0o755 });
    }
    stub('dirname', 'printf "%s\\n" "${1%/*}"');
    stub('uname', 'echo Darwin');
    stub('git', 'exit 0');
    stub('bash', 'exit 0');
    stub('node', 'exit 0');
    if (nbb) {
      stub('nbb', `printf '%s\\n' "$@" >> '${posix(trace)}'\nexit ${launch}`);
    }
    if (npm) {
      stub('npm', `printf '%s\\n' "$*" >> '${posix(npmTrace)}'
case "$1" in
  ls) exit ${dependencies ? 0 : 1} ;;
  ci) exit ${install} ;;
  install) exit 0 ;;
  *) exit 99 ;;
esac`);
    }
    const result = spawnSync(bash, [
      '-c', 'PATH="$1"; export PATH; source "$2"',
      'bootstrap-test', posix(bin), posix(path.join(repo, 'bootstrap.sh')),
    ], {
      encoding: 'utf8',
      timeout: 15000,
      env: {
        ...process.env,
        PATH: posix(bin),
        USER: 'dashboard-test',
        Sw_BASHRC_READ: 'true',
      },
    });
    assert.equal(result.error, undefined);
    const calls = fs.existsSync(trace)
      ? fs.readFileSync(trace, 'utf8').trim().split(/\r?\n/)
      : [];
    if (calls.length) {
      assert.equal(calls.length, 3);
      assert.equal(calls[0], '--classpath');
      assert.ok(calls[1].endsWith('/repo with spaces'), `Unexpected classpath: ${calls[1]}`);
      assert.equal(calls[2], `${calls[1]}/dashboard/main.cljs`);
    }
    const npmCalls = fs.existsSync(npmTrace)
      ? fs.readFileSync(npmTrace, 'utf8').trim().split(/\r?\n/)
      : [];
    return { ...result, calls, npmCalls };
  } finally {
    fs.rmSync(dir, { recursive: true, force: true });
  }
}

let result = check();
assert.equal(result.status, 0, result.stderr);
assert.equal(result.stderr, '');
assert.equal(result.calls.length, 3);
assert.deepEqual(result.npmCalls, ['ls --omit=dev --depth=0']);

result = check({ dependencies: false });
assert.equal(result.status, 0, result.stderr);
assert.deepEqual(result.npmCalls, ['ls --omit=dev --depth=0', 'ci --no-audit --no-fund']);
assert.equal(result.calls.length, 3);

result = check({ dependencies: false, install: 3 });
assert.equal(result.status, 1, result.stderr);
assert.equal(result.calls.length, 0);
assert.match(result.stderr, /Could not install the dashboard's local npm dependencies/);

result = check({ launch: 7 });
assert.equal(result.status, 7, result.stderr);
assert.match(result.stderr, /Dashboard exited with status 7/);

result = check({ nbb: false });
assert.equal(result.status, 1, result.stderr);
assert.deepEqual(result.calls, []);
assert.match(result.stderr, /nbb is not on PATH/);

result = check({ npm: false });
assert.equal(result.status, 1, result.stderr);
assert.equal(result.calls.length, 0);
assert.match(result.stderr, /npm is not on PATH/);

console.log('Bootstrap integration passed: local dependencies, direct nbb launch, and failure propagation.');

const startupHome = fs.mkdtempSync(path.join(os.tmpdir(), 'dotfiles-bash-startup-'));
try {
  const posix = file => file.replaceAll('\\', '/')
    .replace(/^([A-Za-z]):\//, (_, drive) => `/${drive.toLowerCase()}/`);
  const bashrc = posix(path.join(__dirname, '..', 'bash', 'bashrc'));
  fs.writeFileSync(path.join(startupHome, '.bashrc.sys'),
    'backup_count=$(( ${backup_count:-0} + 1 ))\nsource "$DOTFILES_BASHRC"\n');
  for (const [source, expected] of [
    ['source "$DOTFILES_BASHRC"; source "$DOTFILES_BASHRC"', 2],
    ['source "$HOME/.bashrc.sys"', 2],
  ]) {
    const result = spawnSync(bash, [
      '--noprofile', '--norc', '-c',
      `export HOME="$1" DOTFILES_BASHRC="$2"; ${source}; printf 'completed=%s backup=%s guard=%s\\n' "$Sw_BASHRC_READ" "$backup_count" "\${dotfiles_bashrc_loading-unset}"`,
      'bashrc-test', posix(startupHome), bashrc,
    ], { encoding: 'utf8', timeout: 15000 });
    assert.equal(result.error, undefined);
    assert.equal(result.status, 0, result.stderr);
    assert.match(result.stdout, new RegExp(`completed=true backup=${expected} guard=unset`));
  }
  const installHome = path.join(startupHome, 'install home');
  const profile = '# generated by Git for Windows\ntest -f ~/.profile && . ~/.profile\ntest -f ~/.bashrc && . ~/.bashrc\n';
  const previousBashrc = 'source "$DOTFILES_BASHRC"\n';
  fs.mkdirSync(installHome);
  fs.writeFileSync(path.join(installHome, '.bashrc'), previousBashrc);
  fs.writeFileSync(path.join(installHome, '.bash_profile'), profile);
  const installer = posix(path.join(__dirname, '..', 'bash', 'bashrc-install.sh'));
  for (let i = 0; i < 2; i++) {
    const result = spawnSync(bash, [
      '--noprofile', '--norc', '-c', 'export HOME="$1" DOTFILES_BASHRC="$2"; bash "$3"',
      'bashrc-install-test', posix(installHome), bashrc, installer,
    ], { encoding: 'utf8', timeout: 15000 });
    assert.equal(result.error, undefined);
    assert.equal(result.status, 0, result.stderr);
    assert.equal(fs.readFileSync(path.join(installHome, '.bash_profile'), 'utf8'), profile);
    assert.equal(fs.readFileSync(path.join(installHome, '.bashrc.sys'), 'utf8'), previousBashrc);
  }
  const login = spawnSync(bash, [
    '--noprofile', '--norc', '-c',
    'export HOME="$1" DOTFILES_BASHRC="$2"; source "$HOME/.bash_profile"; printf "completed=%s\\n" "$Sw_BASHRC_READ"',
    'bashrc-login-test', posix(installHome), bashrc,
  ], { encoding: 'utf8', timeout: 15000 });
  assert.equal(login.error, undefined);
  assert.equal(login.status, 0, login.stderr);
  assert.match(login.stdout, /completed=true/);
  assert.doesNotMatch(login.stderr, /debug: command not found/);
  console.log('Bash startup passed: recursive backups and repeated sourcing.');
} finally {
  fs.rmSync(startupHome, { recursive: true, force: true });
}

const tasks = JSON.parse(fs.readFileSync(path.join(__dirname, '..', '.vscode', 'tasks.json'), 'utf8'));
const taskRoot = fs.mkdtempSync(path.join(os.tmpdir(), 'dotfiles tasks with spaces-'));
try {
  for (const [label, expected] of [
    ['Dotfiles: Bootstrap', 'bootstrap.sh'],
    ['Bash: Install bashrc', 'bash/bashrc-install.sh'],
    ['Git: Install configuration', 'git/git-config.sh'],
  ]) {
    const task = tasks.tasks.find(entry => entry.label === label);
    assert.ok(task, `Missing ${label}`);
    assert.deepEqual(task.args, [expected]);
    assert.equal(task.command, 'bash');
    assert.equal(task.windows.command, '${env:ProgramFiles}${/}Git${/}bin${/}bash.exe');
    const fixture = path.join(taskRoot, ...expected.split('/'));
    fs.mkdirSync(path.dirname(fixture), { recursive: true });
    fs.writeFileSync(fixture, 'printf "task script reached\\n"\n');
    const executable = process.platform === 'win32'
      ? path.join(process.env.ProgramFiles || 'C:\\Program Files', 'Git', 'bin', 'bash.exe')
      : bash;
    const result = spawnSync(executable, task.args, { cwd: taskRoot, encoding: 'utf8' });
    assert.equal(result.error, undefined);
    assert.equal(result.status, 0, result.stderr);
    assert.equal(result.stdout.trim(), 'task script reached');
  }
  console.log('VS Code Bash tasks passed: Git Bash selection and script paths, including spaces.');
} finally {
  fs.rmSync(taskRoot, { recursive: true, force: true });
}
