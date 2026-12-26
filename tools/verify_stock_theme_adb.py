"""Run the stock theme integration test and capture Android screenshots with ADB."""

import os
import re
import shutil
import subprocess
import sys
from datetime import datetime
from pathlib import Path

if len(sys.argv) not in (3, 4) or (
    len(sys.argv) == 4
    and sys.argv[3] not in ("detail", "set-balance", "barcode", "profit-breakdown")
):
    raise SystemExit(
        "Usage: python tools/verify_stock_theme_adb.py DEVICE FLUTTER "
        "[detail|set-balance|barcode|profit-breakdown]"
    )

sys.stdout.reconfigure(encoding="utf-8", errors="replace")
serial, flutter = sys.argv[1:3]
scenario = sys.argv[3] if len(sys.argv) == 4 else "list"
(
    issue,
    package_issue,
    test,
    env_flag,
    expected_frames,
    screen_height,
) = {
    "list": (159, 159, "stock_theme_test.dart", "PUJANGGA_STOCK_THEME_E2E", 11, 1800),
    "detail": (160, 160, "stock_detail_theme_test.dart", "PUJANGGA_STOCK_DETAIL_E2E", 4, 1800),
    "set-balance": (163, 101, "set_stock_balance_test.dart", "PUJANGGA_SET_BALANCE_E2E", 6, 1800),
    "barcode": (164, 164, "stock_barcode_test.dart", "PUJANGGA_STOCK_BARCODE_E2E", 4, 1800),
    "profit-breakdown": (
        167,
        167,
        "report_profit_breakdown_theme_test.dart",
        "PUJANGGA_PROFIT_BREAKDOWN_E2E",
        8,
        1280,
    ),
}[scenario]
package = f"com.pujanggapos.pujangga_pos.issue{package_issue}e2e"
regular_package = "com.pujanggapos.pujangga_pos"
output = Path(f".dart_tool/issue{issue}-adb")
output.mkdir(exist_ok=True)


def adb(*args):
    return subprocess.check_output(["adb", "-s", serial, *args], timeout=30)


def shell(*args):
    return adb("shell", *args).decode().strip()


def display_override(property_name):
    return re.search(r"Override [^:]+: (\S+)", shell("wm", property_name))


def installed(target):
    return f"package:{target}" in shell("pm", "list", "packages", "-u", target).splitlines()


def find_aapt():
    if executable := shutil.which("aapt"):
        return executable
    sdk = os.environ.get("ANDROID_HOME") or os.environ.get("ANDROID_SDK_ROOT")
    properties = Path("android/local.properties")
    if not sdk and properties.is_file():
        setting = re.search(r"^sdk\.dir=(.+)$", properties.read_text(encoding="utf-8"), re.M)
        if setting:
            sdk = setting[1].replace("\\\\", "\\").replace(r"\:", ":")
    if sdk:
        filename = "aapt.exe" if os.name == "nt" else "aapt"
        tools = sorted((Path(sdk) / "build-tools").glob(f"*/{filename}"), reverse=True)
        if tools:
            return str(tools[0])
    raise RuntimeError("Android SDK build-tools with aapt are required")


if installed(package):
    raise SystemExit(f"Test package already exists: {package}")

regular_installed = installed(regular_package)
env = dict(os.environ, **{env_flag: "1"})
target = f"integration_test/{test}"
defines = ["--dart-define=PUJANGGA_SET_BALANCE_ADB=true"] if scenario == "set-balance" else []
aapt = find_aapt()
# Flutter selects the package before building and could otherwise choose the
# main manifest's ID on a clean checkout. Inspect the built APK first.
subprocess.run(
    [flutter, "build", "apk", "--debug", "--no-pub", *defines, "--target", target],
    env=env, check=True,
)
apk = Path("build/app/outputs/flutter-apk/app-debug.apk")
badging = subprocess.check_output([aapt, "dump", "badging", str(apk)], text=True)
match = re.search(r"^package: name='([^']+)'", badging, re.M)
if not match or match[1] != package:
    raise RuntimeError(f"Expected APK package {package}")
print("Verified APK package", package, flush=True)

size = display_override("size")
density = display_override("density")
night = shell("cmd", "uimode", "night").split()[-1]
stay_awake = shell("settings", "get", "global", "stay_on_while_plugged_in")
with (output / "device.txt").open("w", encoding="utf-8") as info:
    print(datetime.now().astimezone().isoformat(), file=info)
    print(shell("getprop", "ro.product.model"), file=info)
    print(
        "Android", shell("getprop", "ro.build.version.release"),
        "API", shell("getprop", "ro.build.version.sdk"), file=info,
    )
    print(f"720x{screen_height} at 320 dpi, initial mode", night, file=info)

captured = []
try:
    shell("wm", "size", f"720x{screen_height}")
    shell("wm", "density", "320")
    shell("settings", "put", "global", "stay_on_while_plugged_in", "7")
    shell("input", "keyevent", "KEYCODE_WAKEUP")
    shell("cmd", "uimode", "night", "no")
    if scenario == "barcode":
        adb("install", "-g", str(apk))
    with subprocess.Popen(
        [flutter, "test", "-d", serial, "--no-pub", "--no-uninstall",
         "--reporter", "expanded", *defines, target],
        env=env, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
        encoding="utf-8", errors="replace",
    ) as process, (output / "test.log").open("w", encoding="utf-8") as log:
        try:
            for line in process.stdout:
                print(line, end="", flush=True)
                log.write(line)
                log.flush()
                theme = re.search(rf"E2E{issue}_THEME:(dark|light)", line)
                frame = re.search(rf"E2E{issue}_FRAME:([\w-]+)", line)
                if theme:
                    mode = "yes" if theme[1] == "dark" else "no"
                    shell("cmd", "uimode", "night", mode)
                    if shell("cmd", "uimode", "night") != f"Night mode: {mode}":
                        raise RuntimeError(f"Android did not switch to {theme[1]}")
                if frame:
                    foreground = shell("dumpsys", "activity", "activities")
                    if not any(
                        package in activity
                        for activity in foreground.splitlines()
                        if re.search(r"topResumedActivity|mResumedActivity", activity)
                    ):
                        raise RuntimeError("The test app is not in the foreground")
                    if scenario == "barcode" and not any(
                        package in window
                        for window in shell("dumpsys", "window").splitlines()
                        if "mCurrentFocus=" in window
                    ):
                        raise RuntimeError("Another window covers the test app")
                    png = adb("exec-out", "screencap", "-p")
                    if not png.startswith(b"\x89PNG\r\n\x1a\n"):
                        raise RuntimeError(f"ADB did not capture a PNG for {frame[1]}")
                    (output / f"{frame[1]}.png").write_bytes(png)
                    shell("run-as", package, "rm", f"cache/issue{issue}_pending_{frame[1]}")
                    captured.append(frame[1])
                    print("ADB captured", frame[1], flush=True)
        except BaseException:
            process.terminate()
            raise
        result = process.wait(timeout=30)
finally:
    shell("wm", "size", size[1] if size else "reset")
    shell("wm", "density", density[1] if density else "reset")
    shell("cmd", "uimode", "night", night)
    if stay_awake == "null":
        shell("settings", "delete", "global", "stay_on_while_plugged_in")
    else:
        shell("settings", "put", "global", "stay_on_while_plugged_in", stay_awake)
    if installed(package):
        adb("uninstall", package)
    if installed(package) or installed(regular_package) != regular_installed:
        raise RuntimeError("Unexpected Android package state after the test")

print("Screenshots:", ", ".join(captured), flush=True)
raise SystemExit(result or (0 if len(set(captured)) == expected_frames else 1))
