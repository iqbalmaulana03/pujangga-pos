"""Run the stock theme integration test and capture Android screenshots with ADB."""

import os
import re
import subprocess
import sys
from datetime import datetime
from pathlib import Path

if len(sys.argv) != 3:
    raise SystemExit("Usage: python tools/verify_stock_theme_adb.py DEVICE FLUTTER")

sys.stdout.reconfigure(encoding="utf-8", errors="replace")
serial, flutter = sys.argv[1:3]
package = "com.pujanggapos.pujangga_pos.issue159e2e"
output = Path(".dart_tool/issue159-adb")
output.mkdir(exist_ok=True)


def adb(*args):
    return subprocess.check_output(["adb", "-s", serial, *args], timeout=30)


def shell(*args):
    return adb("shell", *args).decode().strip()


def display_override(property_name):
    return re.search(r"Override [^:]+: (\S+)", shell("wm", property_name))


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
    print("720x1800 at 320 dpi, initial mode", night, file=info)

if shell("pm", "list", "packages", "-u", package):
    raise SystemExit(f"Test package already exists: {package}")

env = dict(os.environ, PUJANGGA_STOCK_THEME_E2E="1")
captured = []
try:
    shell("wm", "size", "720x1800")
    shell("wm", "density", "320")
    shell("settings", "put", "global", "stay_on_while_plugged_in", "7")
    shell("input", "keyevent", "KEYCODE_WAKEUP")
    shell("cmd", "uimode", "night", "no")
    with subprocess.Popen(
        [flutter, "test", "-d", serial, "--no-pub", "--reporter", "expanded",
         "integration_test/stock_theme_test.dart"],
        env=env, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
        encoding="utf-8", errors="replace",
    ) as process, (output / "test.log").open("w", encoding="utf-8") as log:
        try:
            for line in process.stdout:
                print(line, end="", flush=True)
                log.write(line)
                log.flush()
                theme = re.search(r"E2E159_THEME:(dark|light)", line)
                frame = re.search(r"E2E159_FRAME:([\w-]+)", line)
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
                    png = adb("exec-out", "screencap", "-p")
                    if not png.startswith(b"\x89PNG\r\n\x1a\n"):
                        raise RuntimeError(f"ADB did not capture a PNG for {frame[1]}")
                    (output / f"{frame[1]}.png").write_bytes(png)
                    shell("run-as", package, "rm", f"cache/issue159_pending_{frame[1]}")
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

print("Screenshots:", ", ".join(captured), flush=True)
raise SystemExit(result or (0 if len(captured) == 11 else 1))
