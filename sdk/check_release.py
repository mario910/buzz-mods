"""Validate the built catalog against a released Studio and its region profiles."""
import argparse
import hashlib
import json
from pathlib import Path
import sys
import tempfile
from zipfile import ZipFile

from buzzmod import EDITIONS, check, invoke


def verify(args):
    sys.path.insert(0, str(args.host.resolve()))
    from launcher.game_profiles import UPDATE_102_LANGUAGES
    expected = {key: sorted(langs) for key, langs in UPDATE_102_LANGUAGES.items()}
    check({key: sorted(langs) for key, langs in EDITIONS.items()} == expected,
          f'SDK editions differ from the host: expected {expected}, got {EDITIONS}')
    catalog = json.loads((args.dist / 'catalog.json').read_bytes())
    check(catalog['schema'] == 1, 'unsupported catalog schema')
    records = {row['id']: row for row in catalog['mods']}
    check(records and len(records) == len(catalog['mods']), 'empty catalog or duplicate IDs')
    check(sorted(r['file'] for r in records.values()) == sorted(p.name for p in args.dist.glob('*.buzzmod')),
          'package list differs from catalog')
    with tempfile.TemporaryDirectory() as tmp:
        runtime = Path(tmp)
        (runtime / 'dev_hdd0').mkdir()
        for mod_id, row in records.items():
            path = args.dist / row['file']
            check(path.stat().st_size == row['size'] and
                  hashlib.sha256(path.read_bytes()).hexdigest() == row['sha256'], f'{mod_id}: digest or size')
            with ZipFile(path) as archive:
                manifest = json.loads(archive.read('manifest.json'))
                check(archive.testzip() is None, f'{mod_id}: damaged archive')
                for key in ('id', 'version', 'apiVersion', 'name', 'description', 'translations'):
                    check(row[key] == manifest[key], f'{mod_id}: catalog mismatch in {key}')
            print(f'Installing {mod_id}', flush=True)
            result = invoke(args, runtime, 'install', '--file', path)
            installed = next((item for item in result['mods'] if item['id'] == mod_id), None)
            check(installed and installed['version'] == row['version'], f'{mod_id}: missing after install')
            if 'studio' in manifest:
                tool = invoke(args, runtime, 'tool', '--id', mod_id)['tool']
                check('sources' in tool, f'{mod_id}: missing Studio form')
        for mod_id in reversed(records):
            invoke(args, runtime, 'uninstall', '--id', mod_id)
        check(not invoke(args, runtime, 'list')['mods'], 'uninstall left mods behind')


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--host', type=Path, required=True)
    parser.add_argument('--studio', type=Path, required=True)
    parser.add_argument('--dist', type=Path, default=Path('dist'))
    verify(parser.parse_args())
