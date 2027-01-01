"""Black-box checks with disposable files and an empty desktop environment."""
import json
import os
from pathlib import Path
import select
import subprocess as sp
import sys
import tempfile
import time

BIN = str(Path(__file__).resolve().with_name('orlad'))


def snapshot(raw, seq, level, flags=(), unavailable=()):
    assert raw.endswith(b'\n') and len(raw) < 4096, raw
    expected = dict(version=1, sequence=seq, brightness=level,
                    flags=list(flags), unavailable=list(unavailable))
    assert json.loads(raw) == expected, (raw, expected)


def status(*args, ok=True, **settings):
    p = sp.run([BIN, *args], env=env | settings, stdin=sp.DEVNULL,
               capture_output=True, timeout=4)
    assert (p.returncode == 0 if ok else 0 < p.returncode < 128), (args, p.returncode, p.stderr)
    if not ok:
        assert not p.stdout
    return p.stdout


class Watch:
    def __init__(self, *args):
        self.p = sp.Popen([BIN, 'watch', *args], env=env, stdin=sp.PIPE,
                          stdout=sp.PIPE, bufsize=0)
        self.seq = 0

    def __enter__(self): return self

    def __exit__(self, kind, value, tb):
        self.p.stdin.close()
        try:
            assert self.p.wait(timeout=3) == 0
            if not kind:
                assert not self.p.stdout.read()
        finally:
            if self.p.poll() is None:
                self.p.kill()
                self.p.wait()
            self.p.stdout.close()

    def send(self, text): self.p.stdin.write(text)

    def quiet(self, seconds=0.15):
        assert not select.select([self.p.stdout], [], [], seconds)[0], self.p.stdout.readline()

    def expect(self, *fields, timeout=3):
        self.seq += 1
        assert select.select([self.p.stdout], [], [], timeout)[0], ('timeout', self.seq, self.p.poll())
        snapshot(self.p.stdout.readline(), self.seq, *fields)


with tempfile.TemporaryDirectory(dir='.') as tmp:
    root = Path(tmp).resolve()
    light = root/'panel'
    runtime = root/'run'
    light.mkdir()
    runtime.mkdir()
    env = dict(HOME=str(root), PATH='', XDG_RUNTIME_DIR=str(runtime),
               ORLAD_BACKLIGHT=str(light), TMPDIR=str(root))
    current = light/'brightness'
    maximum = light/'max_brightness'
    rotation = runtime/'tablet-rotation-locked'
    auto = runtime/'tablet-auto-brightness'
    for args in [[], ['bogus'], ['status', '--provider', 'relative'],
                 ['watch', '--provider'], ['watch', '-c', '/bad']]:
        status(*args, ok=False)
    snapshot(status('status'), 1, -1, [], ['brightness'])
    current.write_text('1\n')
    maximum.write_text('3\n')
    snapshot(status('status', XDG_RUNTIME_DIR=''), 1, 33, [], ['rotation', 'auto-brightness'])
    for bad in ['0', 'garbage', '18446744073709551615']:
        maximum.write_text(bad)
        snapshot(status('status'), 1, -1, [], ['brightness'])
    maximum.write_text('8\n')
    assert status('watch') == b''
    state = root/'state'
    state.mkdir()
    rules = [dict(name='awake', dir=str(runtime), file='awake', mode='file'),
             dict(name='input', dir=str(state), file='disabled', mode='absent'),
             dict(name='reader', dir=str(state), file='driver', mode='directory')]
    for invalid in ['{', json.dumps(rules * 2), json.dumps([rules[0] | {'file': '../bad'}])]:
        status('status', ok=False, ORLAD_MARKERS=invalid)
    env['ORLAD_MARKERS'] = json.dumps(rules)
    with Watch() as w:
        w.send(b'visible\n')
        w.expect(13, ['input'])
        (root/'new').touch()
        (root/'new').replace(runtime/'awake')
        w.expect(13, ['awake', 'input'])
        (state/'disabled').touch()
        w.expect(13, ['awake'])
        (state/'driver').symlink_to(light, target_is_directory=True)
        w.expect(13, ['awake', 'reader'])
        (state/'disabled').unlink()
        w.expect(13, ['awake', 'input', 'reader'])
    state.rename(root/'gone')
    snapshot(status('status'), 1, 13, ['awake'], ['input', 'reader'])
    del env['ORLAD_MARKERS']
    with Watch() as w:
        w.quiet()
        w.send(b'refresh\n')
        w.expect(13)
        rotation.touch()
        w.send(b'vis')
        w.quiet()
        w.send(b'ible\nvisible\nrefresh\n')
        for _ in range(3): w.expect(13, ['rotation'])
        (runtime/'tmp').touch()
        (runtime/'tmp').replace(auto)
        w.expect(13, ['rotation', 'auto-brightness'])
        rotation.unlink()
        w.expect(13, ['auto-brightness'])
        (light/'tmp').write_text('6')
        (light/'tmp').replace(current)
        w.expect(75, ['auto-brightness'])
        w.send(b'other\n\xff\n' + b'x'*1024 + b'\nhidden\nrefresh\n')
        w.expect(75, ['auto-brightness'])
        auto.unlink()
        w.quiet()
        w.send(b'refresh\n')
        w.expect(75)
    print('native snapshots, stdin, atomic replacement and EOF passed', flush=True)

    provider = root/'test provider'
    provider.write_text('#!' + sys.executable + '\n' + '''
from pathlib import Path
import sys, time
root = Path(__file__).parent
with (root/'calls').open('a') as f: print('run', file=f)
data = (root/'reply').read_bytes()
if data == b'fail': sys.exit(7)
if data == b'slow': time.sleep(10)
sys.stdout.buffer.write(data)
''')
    provider.chmod(0o700)
    args = ['--provider', str(provider)]
    reply = root/'reply'
    calls = root/'calls'
    failure = (-1, [], ['brightness', 'flags', 'provider'])
    snapshot(status('status', '--provider', str(root/'missing')), 1, *failure)
    for bad in [b'fail', b'', b'\xff', b'12%\nbad flag\n', b'x'*9000, b'slow']:
        reply.write_bytes(bad)
        snapshot(status('status', *args), 1, *failure)
    reply.write_text('unknown\nrotation\n')
    snapshot(status('status', *args), 1, -1, ['rotation'], ['brightness'])
    reply.write_text('42%\nrotation\nperformance\nrotation\n')
    calls.unlink()
    env['ORLAD_SUPPLEMENT'] = str(provider)
    with Watch() as w:
        w.send(b'visible\n')
        w.expect(75, ['performance', 'rotation'])
        auto.touch()
        w.expect(75, ['auto-brightness', 'performance', 'rotation'])
        assert calls.read_text() == 'run\n'
        w.send(b'hidden\n')
    auto.unlink()
    snapshot(status('status', ORLAD_SUPPLEMENT=str(root/'missing')), 1, *failure)
    del env['ORLAD_SUPPLEMENT']
    calls.unlink()
    rich = (42, ['performance', 'rotation'])
    assert status('watch', *args) == b'' and not calls.exists()
    with Watch(*args) as w:
        w.quiet()
        assert not calls.exists()
        w.send(b'visible\n')
        w.expect(*rich)
        assert calls.read_text() == 'run\n'
        w.send(b'visible\nrefresh\n')
        w.expect(*rich)
        w.expect(*rich)
        w.quiet(8.6)
        assert calls.read_text().count('run') == 4
        reply.write_text('80%\npower-saver\n')
        w.expect(80, ['power-saver'], timeout=9)
        w.send(b'hidden\nrefresh\n')
        w.expect(80, ['power-saver'])
        before = calls.read_text()
        reply.write_text('fail')
        w.quiet(8.5)
        assert calls.read_text() == before
        w.send(b'visible\n')
        w.expect(*failure)
        reply.write_text('23%\n')
        w.send(b'refresh\n')
        w.expect(23)
    print('provider bounds, forced snapshots, 8s visible dedupe, hidden idle and recovery passed')
