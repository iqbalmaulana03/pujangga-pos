"""Run #76 UI/SQLite E2E in a dedicated Android package; retain small logs only."""
import argparse
from datetime import datetime, timezone
import hashlib
import json
import os
from pathlib import Path
import subprocess
import sys


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--device', required=True)
    parser.add_argument('--flutter', required=True)
    parser.add_argument('--adb', default='adb')
    parser.add_argument('--reuse-built-apk', action='store_true',
                        help='Reuse only an APK matching the previous result and current sources')
    args = parser.parse_args()
    root = Path(__file__).resolve().parents[1]
    output = root / '.tmp/wholesale-e2e'
    output.mkdir(parents=True, exist_ok=True)
    package = 'com.pujanggapos.pujangga_pos.pr87e2e'
    adb = [args.adb, '-s', args.device]
    target = 'integration_test/wholesale_discount_test.dart'
    env = dict(os.environ, PUJANGGA_WHOLESALE_E2E='1')

    def capture(command):
        return subprocess.check_output(command, cwd=root, text=True, encoding='utf-8').strip()

    def inventory():
        return set(capture(adb + ['shell', 'pm', 'list', 'packages', 'pujangga']).splitlines())

    before = inventory()
    if 'package:' + package in before:
        raise RuntimeError('Test package already exists; refusing to replace unknown data')
    result = {'source_revision': capture(['git', 'rev-parse', 'HEAD']),
              'started_utc': datetime.now(timezone.utc).isoformat(),
              'test_sha256': hashlib.sha256((root / target).read_bytes()).hexdigest(),
              'controller_sha256': hashlib.sha256((root / 'lib/features/transaksi/presentation/controllers/transaksi_controller.dart').read_bytes()).hexdigest(),
              'before': sorted(before), 'package': package,
              'device_android': capture(adb + ['shell', 'getprop', 'ro.build.version.release'])}
    installed = False
    try:
        apk = root / 'build/app/outputs/flutter-apk/app-debug.apk'
        if args.reuse_built_apk:
            previous = json.loads((output / 'result.json').read_text(encoding='utf-8'))
            for key in ['source_revision', 'test_sha256', 'controller_sha256']:
                if previous.get(key) != result[key]:
                    raise RuntimeError('Sources changed; rebuild required')
            if previous.get('apk_sha256') != hashlib.sha256(apk.read_bytes()).hexdigest():
                raise RuntimeError('APK changed; rebuild required')
        else:
            with (output / 'build.log').open('w', encoding='utf-8') as log:
                subprocess.run([args.flutter, 'build', 'apk', '--debug', '--no-pub',
                                '--target-platform', 'android-arm64', '--target', target],
                               cwd=root, env=env, stdout=log, stderr=subprocess.STDOUT, check=True)
        sdk_line = next(line for line in (root / 'android/local.properties').read_text().splitlines()
                        if line.startswith('sdk.dir='))
        sdk = Path(sdk_line.split('=', 1)[1].replace('\\\\', '\\').replace('\\:', ':'))
        aapt = sorted((sdk / 'build-tools').glob('*/aapt.exe'))[-1]
        manifest = capture([str(aapt), 'dump', 'badging', str(apk)])
        if f"package: name='{package}'" not in manifest:
            raise RuntimeError('Wrong APK package; installation refused')
        result['apk_sha256'] = hashlib.sha256(apk.read_bytes()).hexdigest()
        subprocess.run(adb + ['install', '--no-streaming', str(apk)], check=True)
        installed = True
        subprocess.run(adb + ['shell', 'pm', 'grant', package, 'android.permission.CAMERA'], check=True)
        command = [args.flutter, 'test', target, '-d', args.device, '--no-pub',
                   '--no-uninstall', '--reporter', 'expanded']
        with (output / 'run.log').open('w', encoding='utf-8') as log:
            completed = subprocess.run(command, cwd=root, env=env, stdout=log, stderr=subprocess.STDOUT)
        result['tested_apk_sha256'] = hashlib.sha256(apk.read_bytes()).hexdigest()
        lines = (output / 'run.log').read_text(encoding='utf-8').splitlines()
        result['evidence'] = [line for line in lines if 'E2E87_' in line]
        result['exit_code'] = completed.returncode
        if completed.returncode != 0:
            raise RuntimeError('E2E failed; inspect .tmp/wholesale-e2e/run.log')
        if sum('E2E87_PASS:' in line for line in lines) != 18 or sum('E2E87_DURABLE:' in line for line in lines) != 3:
            raise RuntimeError('Missing expected checkout or persistence evidence')
        result['status'] = 'passed'
    except Exception as error:
        result['status'] = 'failed'
        result['error_type'] = type(error).__name__
        raise
    finally:
        if installed:
            subprocess.run(adb + ['uninstall', package], check=True)
        after = inventory()
        result['after'] = sorted(after)
        result['package_inventory_preserved'] = before == after
        result['finished_utc'] = datetime.now(timezone.utc).isoformat()
        (output / 'result.json').write_text(json.dumps(result, indent=2) + '\n', encoding='utf-8')
        if after != before:
            raise RuntimeError('Package inventory changed unexpectedly')
    print(json.dumps(result, indent=2))


if __name__ == '__main__':
    sys.exit(main())
