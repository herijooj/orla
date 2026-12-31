"""Read-only Linux comparison. Pass an orlad binary and optionally a trusted status script.
The script is invoked repeatedly. Only aggregated timings are printed, not device state.
"""
import argparse
import json
import os
from pathlib import Path
import resource
import selectors
import statistics
import subprocess
import time

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument('binary', type=Path)
parser.add_argument('--provider', type=Path)
parser.add_argument('--samples', type=int, default=12)
parser.add_argument('--hidden-seconds', type=float, default=9)
args = parser.parse_args()
if args.samples < 2 or args.hidden_seconds < 0:
    parser.error('need at least two samples and non-negative hidden time')
binary = str(args.binary.resolve(strict=True))
provider = str(args.provider.resolve(strict=True)) if args.provider else None


def cpu():
    r = resource.getrusage(resource.RUSAGE_CHILDREN)
    return (r.ru_utime + r.ru_stime) * 1000


def summary(name, elapsed, cpu_ms):
    print(f'{name}: median {statistics.median(elapsed):.2f} ms, '
          f'max {max(elapsed):.2f} ms, mean CPU {cpu_ms / len(elapsed):.2f} ms')


def measure(cmd, label):
    elapsed = []
    start = cpu()
    for _ in range(args.samples):
        t = time.monotonic()
        data = subprocess.check_output(cmd, timeout=5)
        elapsed.append((time.monotonic() - t) * 1000)
        if label != 'legacy':
            snap = json.loads(data)
            assert snap['version'] == 1 and isinstance(snap['flags'], list)
    summary(label, elapsed, cpu() - start)


def sample(p):
    proc = Path('/proc') / str(p.pid)
    ticks = (proc / 'stat').read_text().rsplit(')', 1)[-1].split()
    pss = int(next(s for s in (proc / 'smaps_rollup').read_text().splitlines()
                   if s.startswith('Pss:')).split()[1])
    return sum(map(int, ticks[11:15])), pss


def watch(extra, label):
    start = cpu()
    t = time.monotonic()
    p = subprocess.Popen([binary, 'watch', *extra], stdin=subprocess.PIPE,
                         stdout=subprocess.PIPE, bufsize=0)
    try:
        with selectors.DefaultSelector() as selector:
            selector.register(p.stdout, selectors.EVENT_READ)
            seq = -1
            def receive():
                nonlocal seq
                assert selector.select(4), 'missing snapshot'
                result = json.loads(p.stdout.readline(65537))
                assert result['version'] == 1 and result['sequence'] > seq
                assert 'provider' not in result['unavailable']
                seq = result['sequence']
            p.stdin.write(b'visible\n')
            receive()
            first = (time.monotonic() - t) * 1000
            times = []
            for _ in range(args.samples):
                t = time.monotonic()
                p.stdin.write(b'refresh\n')
                receive()
                times.append((time.monotonic() - t) * 1000)
            p.stdin.write(b'hidden\n')
            time.sleep(.1)
            ticks, pss = sample(p)
            assert not selector.select(args.hidden_seconds), 'unexpected output while hidden'
            delta = sample(p)[0] - ticks
            p.stdin.close()
            assert p.wait(timeout=3) == 0
            print(f'{label}: first {first:.2f} ms, refresh median {statistics.median(times):.2f} ms, '
                  f'PSS {pss} KiB, hidden CPU {delta * 1000 / os.sysconf("SC_CLK_TCK"):.1f} ms '
                  f'over {args.hidden_seconds}s; total CPU {cpu() - start:.2f} ms')
    finally:
        if p.poll() is None:
            p.kill()
            p.wait()
        p.stdout.close()
        p.stdin.close()


if __name__ == '__main__':
    if provider:
        measure([provider], 'legacy')
    measure([binary, 'status'], 'native (brightness and runtime flags only)')
    watch([], 'native watch')
    if provider:
        watch(['--provider', provider], 'compatibility watch')
