"""Linux integration: run in a systemd user session. Only a disposable unit is stopped."""
import json
import os
from pathlib import Path
import select
import subprocess as sp
import sys
import tempfile
import time
import uuid

binary = str(Path(sys.argv[1]).resolve(strict=True))
unit = f'orlad-fixture-{uuid.uuid4().hex}.service'
with tempfile.TemporaryDirectory() as tmp:
    root = Path(tmp)
    state = root / 'state'
    cache = root / 'cache'
    calls = root / 'calls'
    helper = root / 'helper'
    helper.write_text(f'#!{sys.executable}\nfrom pathlib import Path\n'
                      'p = Path(__file__).parent / "calls"\n'
                      'with p.open("a") as f: print("run", file=f)\n'
                      'print("-1\\nperformance")\n')
    helper.chmod(0o700)
    state.touch()
    os.utime(state, (1, 1))
    cache.write_text(f'{int(time.time())} balanced\n')
    env = {k: v for k, v in os.environ.items() if not k.startswith('ORLAD_')}
    env.update(ORLAD_BUS='1', ORLAD_NIGHT_UNIT=unit, ORLAD_PROFILE_DIR=tmp,
               ORLAD_STATE_FILE='state', ORLAD_PROFILE_CACHE=str(cache),
               ORLAD_SUPPLEMENT=str(helper), ORLAD_BACKLIGHT=tmp)
    broken = env | {'DBUS_SESSION_BUS_ADDRESS': f'unix:path={tmp}/missing'}
    assert 'provider' in json.loads(sp.check_output([binary, 'status'], env=broken, timeout=4))['unavailable']
    sp.run(['systemd-run', '--user', '--collect', '--quiet', '--unit', unit, 'sleep', '60'], check=True)
    try:
        with sp.Popen([binary, 'watch'], env=env, stdin=sp.PIPE, stdout=sp.PIPE, bufsize=0) as p:
            def read():
                assert select.select([p.stdout], [], [], 3)[0], 'no event before periodic timer'
                data = json.loads(p.stdout.readline())
                assert 'provider' not in data['unavailable'], data
                return data['flags']

            try:
                p.stdin.write(b'visible\n')
                flags = read()
                assert 'night' in flags and 'balanced' in flags and not calls.exists(), flags
                sp.run(['systemctl', '--user', 'stop', unit], check=True)
                assert 'night' not in read()
                assert not calls.exists()
                (root / 'next').touch()
                (root / 'next').replace(state)
                assert 'performance' in read() and calls.exists()
                p.stdin.write(b'hidden\n')
                time.sleep(.2)
                state.touch()
                assert not select.select([p.stdout], [], [], .4)[0]
                for fd in Path(f'/proc/{p.pid}/fd').iterdir():
                    if int(fd.name) > 2:  # stderr may itself be a journald socket
                        assert not os.readlink(fd).startswith(('socket:', 'anon_inode:inotify'))
                p.stdin.close()
                assert p.wait(timeout=3) == 0
            finally:
                if p.poll() is None:
                    p.kill()
    finally:
        sp.run(['systemctl', '--user', 'stop', unit], stderr=sp.DEVNULL)
print('D-Bus events, missing bus, profile invalidation and hidden disconnect passed')
