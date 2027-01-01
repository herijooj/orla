"""Compare a trusted status executable and a complete watch command on Linux.

Supply separate warmed caches for the two commands. Run on a stable desktop;
external changes can legitimately fail parity. Measures status collectors, not Qt.
"""
import argparse
import json
from pathlib import Path
import resource
import select
import subprocess as sp
import time


def cpu():
    usage = resource.getrusage(resource.RUSAGE_CHILDREN)
    return usage.ru_utime + usage.ru_stime


def ticks(pid):
    stat = Path(f'/proc/{pid}/stat').read_text().rsplit(')', 1)[1].split()
    return tuple(map(int, stat[11:15]))  # own and waited children


def compare(args):
    before = cpu()
    legacy = 0
    pss = 0
    start = time.monotonic()
    with sp.Popen(args.stream, stdin=sp.PIPE, stdout=sp.PIPE, bufsize=0) as child:
        try:
            for i in range(args.samples):
                time.sleep(max(0, start + i * args.interval - time.monotonic()))
                t = cpu()
                lines = sp.check_output([args.legacy], timeout=5, text=True).splitlines()
                legacy += cpu() - t
                child.stdin.write(b'visible\n' if not i else b'refresh\n')
                assert select.select([child.stdout], [], [], 4)[0], 'missing response'
                data = json.loads(child.stdout.readline(65537))
                assert data['version'] == 1 and data['sequence'] == i + 1, 'unexpected observation'
                assert not data['unavailable'], 'incomplete observation'
                assert int(lines[0].removesuffix('%')) == data['brightness'], 'brightness mismatch'
                assert set(lines[1:]) == set(data['flags']), 'flag mismatch'
                mem = Path(f'/proc/{child.pid}/smaps_rollup').read_text().splitlines()
                pss = max(pss, int(next(s for s in mem if s.startswith('Pss:')).split()[1]))
            duration = time.monotonic() - start
            child.stdin.write(b'hidden\n')
            time.sleep(.2)
            idle = ticks(child.pid)
            assert not select.select([child.stdout], [], [], 9)[0], 'unexpected hidden output'
            assert ticks(child.pid) == idle, 'CPU ticks while hidden'
            child.stdin.close()
            assert child.wait(timeout=3) == 0
        finally:
            if child.poll() is None:
                child.kill()
    stream = cpu() - before - legacy
    print(f'{args.samples} matches in {duration:.1f}s; CPU including children: '
          f'legacy {legacy:.3f}s, stream {stream:.3f}s, reduction {1-stream/legacy:.1%}; '
          f'post-sample watcher PSS <= {pss} KiB', flush=True)


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--samples', type=int, default=17)
    parser.add_argument('--interval', type=float, default=7.7)
    parser.add_argument('--runs', type=int, default=2)
    parser.add_argument('legacy', type=Path)
    parser.add_argument('stream', nargs='+')
    options = parser.parse_args()
    if options.samples < 2 or options.runs < 1 or not 0 < options.interval < 8:
        parser.error('need at least two samples, one run and a sub-eight-second interval')
    for _ in range(options.runs):
        compare(options)
