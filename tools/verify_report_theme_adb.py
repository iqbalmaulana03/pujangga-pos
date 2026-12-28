"""Run Android report theme integration tests and capture ADB frames."""

import json
import os
import re
import subprocess
import sys
from datetime import datetime
from pathlib import Path

if len(sys.argv) not in (3, 4) or (
    len(sys.argv) == 4 and sys.argv[3] not in ("trends", "items", "capital", "employees")
):
    raise SystemExit(
        "Usage: python tools/verify_report_theme_adb.py DEVICE FLUTTER "
        "[trends|items|capital|employees]"
    )

sys.stdout.reconfigure(encoding="utf-8", errors="replace")
serial, flutter = sys.argv[1:3]
scenario = sys.argv[3] if len(sys.argv) == 4 else "summary"
issue = {"summary": 165, "trends": 168, "items": 169, "capital": 170, "employees": 171}[scenario]
root = Path(__file__).resolve().parents[1]
output = root / ".dart_tool" / f"issue{issue}-adb"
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
    modes = [("no", False), ("yes", True)] if scenario == "summary" else [("no", False)]
    for mode, dark in modes:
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
        if scenario != "summary":
            command.append(f"--dart-define=PUJANGGA_REPORT_{scenario.upper()}_E2E=true")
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
            expected_theme = "dark" if dark else "light"
            for line in process.stdout:
                print(line, end="", flush=True)
                log.write(line)
                log.flush()
                switch = re.search(r"E2E_REPORT_SET_NIGHT:(dark|light)", line)
                if scenario != "summary" and switch:
                    expected_theme = switch[1]
                    shell("cmd", "uimode", "night", "yes" if expected_theme == "dark" else "no")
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
if scenario == "trends":
    expected = [
        "trend-light", "trend-dark", "comparison-dark", "comparison-light",
        "no-payments-light", "no-payments-dark",
    ]
if scenario == "items":
    expected = [
        "items-light", "items-dark", "items-light-restored",
        "items-empty-light", "items-empty-dark",
    ]
if scenario == "capital":
    expected = [
        "capital-positive-light", "capital-positive-dark",
        "capital-positive-light-restored", "capital-negative-light",
        "capital-negative-dark", "capital-empty-dark", "capital-empty-light",
    ]
if scenario == "employees":
    expected = [
        "employees-light", "employees-dark", "employees-light-restored",
        "employees-empty-light", "employees-empty-dark",
    ]
if (
    exit_codes != [0] * len(modes)
    or captured != expected
    or not before_packages.issubset(after_packages)
    or installed(package)
    or override("size") != size
    or override("density") != density
    or shell("cmd", "uimode", "night").split()[-1] != night
):
    raise SystemExit(f"Issue #{issue} Android E2E failed")
print(f"ISSUE{issue}_E2E_PASS: {len(captured)} ADB frames and device state restored")
