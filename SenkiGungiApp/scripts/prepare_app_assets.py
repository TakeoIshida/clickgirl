#!/usr/bin/env python3
from pathlib import Path
import subprocess

WORKSPACE = Path(__file__).resolve().parents[2]
SOURCE = WORKSPACE / 'outputs' / 'senki_gungi' / 'production_normalized'
DEST = Path(__file__).resolve().parents[1] / 'App' / 'Resources' / 'Characters'

def main():
    DEST.mkdir(parents=True, exist_ok=True)
    paths = sorted(SOURCE.rglob('*.png'))
    if len(paths) != 154:
        raise RuntimeError(f'expected 154 normalized PNGs, found {len(paths)}')
    for source in paths:
        subprocess.run(['/usr/bin/sips', '-z', '768', '512', str(source), '--out', str(DEST / source.name)], check=True, stdout=subprocess.DEVNULL)
    print(f'prepared={len(paths)} destination={DEST}')

if __name__ == '__main__':
    main()
