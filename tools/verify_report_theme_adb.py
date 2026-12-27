"""Run issue #165 report theme integration tests and capture ADB frames."""

import json
import os
import re
import subprocess
import sys
from datetime import datetime
from pathlib import Path

if len(sys.argv) != 3:
    raise SystemExit("Usage: python tools/verify_report_theme_adb.py DEVICE FLUTTER")

sys.stdout.reconfigure(encoding="utf-8", errors="replace")
serial, flutter = sys.argv[1:3]
root = Path(__file__).resolve().parents[1]
output = root / ".dart_tool" / "issue165-adb"
output.mkdir(parents=True, exist_ok=True)
package = "com.pujanggapos.pujangga_pos.pr94e2e"
target = "integration_test/report_query_e2e_test.dart"


def adb(*args):
    return subprocess.check_output(["adb", "-s", serial, *args], timeout=30)


def shell(*args):
    return adb("shell", *args).decode(errors="replace").strip()


def installed(name):
    return f"package:{name}" in shell("pm", "list", "packages").splitlines()


def override(name):
    match = re.search(r"Override [^:]+: (\S+)", shell("wm", name))
    return match[1] if match else None


if installed(package):
    raise SystemExit(f"Test package already exists: {package}")

before_packages = set(shell("pm", "list", "packages", "pujangga").splitlines())
size = override("size")
density = override("density")
night = shell("cmd", "uimode", "night").split()[-1]
captured = []
exit_codes = []

try:
    shell("wm", "size", "720x1280")
    shell("wm", "density", "320")
    for mode, dark in [("no", False), ("yes", True)]:
        shell("cmd", "uimode", "night", mode)
        env = dict(os.environ, PUJANGGA_REPORT_E2E="1")
        define = "true" if dark else "false"
        command = [
            flutter,
            "test",
            target,
            "-d",
            serial,
            "--no-pub",
            "--no-uninstall",
            "--reporter",
            "expanded",
            "--dart-define=PUJANGGA_REPORT_ADB_E2E=true",
            "--dart-define=PUJANGGA_REPORT_DARK_E2E=" + define,
        ]
        log_path = output / ("test-dark.log" if dark else "test-light.log")
        with subprocess.Popen(
            command,
            cwd=root,
            env=env,
            stdout=subprocess.PIPE,
            stderr=subprocess.STDOUT,
            encoding="utf-8",
            errors="replace",
        ) as process, log_path.open("w", encoding="utf-8") as log:
            for line in process.stdout:
                print(line, end="", flush=True)
                log.write(line)
                log.flush()
                expected_theme = "dark" if dark else "light"
                theme = re.search(r"E2E165_THEME:(dark|light)", line)
                brightness = re.search(r"E2E165_FRAME_BRIGHTNESS:(dark|light)", line)
                if brightness and brightness[1] != expected_theme:
                    raise RuntimeError(
                        f"Expected actual {expected_theme} brightness, got {brightness[1]}"
                    )
                frame_match = re.search(r"E2E165_FRAME:([\w-]+)", line)
                if theme and theme[1] != expected_theme:
                    raise RuntimeError(f"Expected {mode} theme, got {theme[1]}")
                if frame_match:
                    frame_name = frame_match[1]
                    resumed = shell("dumpsys", "activity", "activities")
                    if not any(
                        package in row
                        for row in resumed.splitlines()
                        if "topResumedActivity" in row or "mResumedActivity" in row
                    ):
                        raise RuntimeError("Test package is not foreground")
                    png = adb("exec-out", "screencap", "-p")
                    if not png.startswith(b"\x89PNG\r\n\x1a\n"):
                        raise RuntimeError(f"ADB did not capture PNG for {frame_name}")
                    (output / f"{frame_name}.png").write_bytes(png)
                    shell("run-as", package, "rm", f"cache/issue165_pending_{frame_name}")
                    captured.append(frame_name)
                    print(f"ADB captured {frame_name}", flush=True)
            exit_codes.append(process.wait(timeout=30))
finally:
    shell("wm", "size", size or "reset")
    shell("wm", "density", density or "reset")
    shell("cmd", "uimode", "night", night)
    if installed(package):
        subprocess.run(["adb", "-s", serial, "uninstall", package], check=True)
    after_packages = set(shell("pm", "list", "packages", "pujangga").splitlines())
    (output / "device.json").write_text(
        json.dumps(
            {
                "timestamp": datetime.now().astimezone().isoformat(),
                "serial": serial,
                "model": shell("getprop", "ro.product.model"),
                "android": shell("getprop", "ro.build.version.release"),
                "sdk": shell("getprop", "ro.build.version.sdk"),
                "package": package,
                "override_during_test": {"size": "720x1280", "density": "320"},
                "restored_size": shell("wm", "size"),
                "restored_density": shell("wm", "density"),
                "restored_night": shell("cmd", "uimode", "night"),
                "exit_codes": exit_codes,
                "captured": captured,
                "packages_preserved": before_packages.issubset(after_packages),
            },
            indent=2,
        )
        + "\n",
        encoding="utf-8",
    )

expected = [
    "01-report-closed-light",
    "02-report-open-light",
    "01-report-closed-dark",
    "02-report-open-dark",
]
if exit_codes != [0, 0] or captured != expected:
    raise SystemExit("Issue #165 Android E2E failed")
print("ISSUE165_E2E_PASS: light/dark runs, four ADB frames, package preservation")
