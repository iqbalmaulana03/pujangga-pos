"""Verify the real Android Sharesheet using a dedicated app/database; never send."""
import argparse
import json
import os
from pathlib import Path
import subprocess
import sys
import time


def main():
    sys.stdout.reconfigure(encoding='utf-8', errors='replace')
    parser = argparse.ArgumentParser()
    parser.add_argument('--device', required=True)
    parser.add_argument('--flutter', required=True)
    parser.add_argument('--switch-theme', action='store_true',
                        help='Exercise system theme changes on a disposable emulator')
    args = parser.parse_args()
    root = Path(__file__).resolve().parents[1]
    output = root / 'build/receipt-share-e2e'
    output.mkdir(parents=True, exist_ok=True)
    adb = ['adb', '-s', args.device]
    package = 'com.pujanggapos.pujangga_pos.issue55e2e'
    target = 'integration_test/receipt_share_test.dart'
    environment = dict(os.environ, PUJANGGA_RECEIPT_E2E='1')

    def adb_text(*command):
        return subprocess.check_output(adb + list(command), text=True, encoding='utf-8', errors='replace')

    def inventory():
        return set(adb_text('shell', 'pm', 'list', 'packages', 'pujangga').splitlines())

    before = inventory()
    if f'package:{package}' in before:
        raise RuntimeError('Use a clean device without an existing test package')
    abi = adb_text('shell', 'getprop', 'ro.product.cpu.abi').strip()
    target_platform = {'arm64-v8a': 'android-arm64', 'x86_64': 'android-x64'}[abi]
    defines = []
    if args.switch_theme:
        if not args.device.startswith('emulator-') or before:
            raise RuntimeError('Theme test requires a clean emulator')
        if adb_text('shell', 'cmd', 'uimode', 'night').strip() != 'Night mode: no':
            raise RuntimeError('Start the disposable emulator in light mode')
        defines = ['--dart-define=RECEIPT_THEME_SWITCH=true']
    with (output / 'build.log').open('w', encoding='utf-8') as log:
        subprocess.run([args.flutter, 'build', 'apk', '--debug', '--no-pub',
                        '--target-platform', target_platform, '--target', target, *defines],
                       cwd=root, env=environment, stdout=log, stderr=subprocess.STDOUT, check=True)
    sdk_line = next(line for line in (root / 'android/local.properties').read_text().splitlines()
                    if line.startswith('sdk.dir='))
    sdk = Path(sdk_line.split('=', 1)[1].replace('\\\\', '\\').replace('\\:', ':'))
    aapt = sorted((sdk / 'build-tools').glob('*/aapt.exe'))[-1]
    apk = root / 'build/app/outputs/flutter-apk/app-debug.apk'
    manifest = subprocess.check_output([str(aapt), 'dump', 'badging', str(apk)], text=True)
    if f"package: name='{package}'" not in manifest:
        raise RuntimeError('Wrong package: refusing device execution')
    process = subprocess.Popen([args.flutter, 'test', target, '-d', args.device,
                               '--no-pub', '--no-uninstall', '--reporter', 'expanded', *defines],
                              cwd=root, env=environment, stdout=subprocess.PIPE,
                              stderr=subprocess.STDOUT, text=True, encoding='utf-8', errors='replace')
    chooser_verified = False
    try:
        with (output / 'run.log').open('w', encoding='utf-8') as log:
            for line in process.stdout:
                print(line, end='', flush=True)
                log.write(line)
                log.flush()
                if args.switch_theme and 'E2E_RECEIPT_' in line:
                    marker = line.strip().split('E2E_RECEIPT_')[-1]
                    if marker in ('tunai_light', 'tunai_dark', 'qris_dark', 'qris_light'):
                        time.sleep(0.4)
                        activity = adb_text('shell', 'dumpsys', 'activity', 'activities')
                        if not any(package in row and 'ResumedActivity' in row
                                   for row in activity.splitlines()):
                            raise RuntimeError('Test receipt is not foreground')
                        (output / f'{marker}.png').write_bytes(
                            subprocess.check_output(adb + ['exec-out', 'screencap', '-p']))
                        adb_text('shell', 'run-as', package, 'rm', f'cache/pending_{marker}')
                        if marker in ('tunai_light', 'qris_dark'):
                            adb_text('shell', 'cmd', 'uimode', 'night',
                                     'yes' if marker == 'tunai_light' else 'no')
                if 'E2E_SHARE_OPEN' in line:
                    for _ in range(20):
                        activity = adb_text('shell', 'dumpsys', 'activity', 'activities')
                        resumed = [row.strip() for row in activity.splitlines()
                                   if 'mResumedActivity' in row or 'topResumedActivity' in row]
                        if any('ChooserActivity' in row for row in resumed):
                            chooser_verified = True
                            # Persist only activity identity; no contacts or personal share targets.
                            (output / 'chooser-activity.txt').write_text('\n'.join(resumed))
                            print('HOST_NATIVE_CHOOSER_VERIFIED', flush=True)
                            adb_text('shell', 'input', 'keyevent', '4')
                            break
                        time.sleep(1)
                    if not chooser_verified:
                        raise RuntimeError('Android Sharesheet did not become foreground')
        code = process.wait()
        after = inventory()
        result = {'exit_code': code, 'native_chooser_verified': chooser_verified,
                  'existing_packages_preserved': before.issubset(after), 'package': package}
        (output / 'result.json').write_text(json.dumps(result, indent=2))
        if code or not chooser_verified or not before.issubset(after):
            raise RuntimeError('Receipt share E2E failed; inspect bounded build/run logs')
    finally:
        if args.switch_theme:
            adb_text('shell', 'cmd', 'uimode', 'night', 'no')
        if process.poll() is None:
            process.terminate()
            process.wait(timeout=15)


if __name__ == '__main__':
    main()
