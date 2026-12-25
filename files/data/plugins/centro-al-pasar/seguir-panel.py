import fcntl
from contextlib import contextmanager
import json
import os
from pathlib import Path
import signal
import subprocess
import sys
from tempfile import NamedTemporaryFile
from time import monotonic, sleep
from uuid import uuid4


CLOSE_DELAY = 0.10
POINTER_POLL_INTERVAL = 0.04
CONFIG_BASE = Path(os.environ.get("NOCTALIA_CONFIG_HOME") or os.environ.get("XDG_CONFIG_HOME") or Path.home() / ".config")
CALENDAR_OVERRIDE = CONFIG_BASE / "noctalia/zzzz-calendario-hover-temporal.toml"
RUNTIME_DIR = Path(os.environ.get("XDG_RUNTIME_DIR", f"/run/user/{os.getuid()}"))
REQUEST_PATH = RUNTIME_DIR / "noctalia-centro-al-pasar-request.json"
LOCK_PATH = RUNTIME_DIR / "noctalia-centro-al-pasar.lock"
POSITION_BY_TAB = {"calendar": "top_center", "weather": "top_left"}


def hypr(command):
    result = subprocess.run(
        ["hyprctl", "-j", command], capture_output=True, check=True, timeout=1,
    )
    return json.loads(result.stdout)


def attached_panels():
    return {
        layer["address"]: layer
        for layers in hypr("layers").get("DP-1", {}).get("levels", {}).values()
        for layer in layers
        if layer["namespace"] == "noctalia-attached-panel"
    }


def in_hover_region(cursor, trigger, panel):
    x, y = cursor["x"], cursor["y"]
    panel_x, panel_y = panel["x"], panel["y"]
    inside_panel = (
        panel_x - 5 <= x <= panel_x + panel["w"] + 5
        and panel_y - 5 <= y <= panel_y + panel["h"] + 5
    )
    between_button_and_panel = (
        abs(x - trigger["x"]) <= 22
        and trigger["y"] - 34 <= y <= max(trigger["y"] + 12, panel_y + 5)
    )
    return inside_panel or between_button_and_panel


def noctalia_command(*args):
    result = subprocess.run(
        ["noctalia", "msg", *args], capture_output=True, text=True, check=True, timeout=2,
    )
    if result.stdout.lstrip().startswith("error:"):
        raise ValueError(result.stdout.strip())


def panel_command(action, *context):
    noctalia_command(action, "control-center", *context)


def clear_calendar_override():
    if CALENDAR_OVERRIDE.exists():
        CALENDAR_OVERRIDE.unlink()
        noctalia_command("config-reload")


@contextmanager
def calendar_position(tab):
    position = POSITION_BY_TAB.get(tab)
    if position is None:
        yield
        return

    temporary_path = None
    try:
        with NamedTemporaryFile(mode="w", dir=CALENDAR_OVERRIDE.parent, delete=False) as temporary:
            temporary_path = Path(temporary.name)
            temporary.write(f'[shell.panel]\ncontrol_center_position = "{position}"\n')
        temporary_path.replace(CALENDAR_OVERRIDE)
        noctalia_command("config-reload")
        yield
    finally:
        if temporary_path is not None:
            temporary_path.unlink(missing_ok=True)
        clear_calendar_override()


def current_request():
    try:
        return json.loads(REQUEST_PATH.read_text())
    except (OSError, ValueError):
        return None


def request_is_current(request):
    try:
        cursor = hypr("cursorpos")
    except (OSError, ValueError, subprocess.SubprocessError):
        return False
    return (
        monotonic() - request["created"] < 1.5
        and abs(cursor["x"] - request["cursor"]["x"]) <= 20
        and abs(cursor["y"] - request["cursor"]["y"]) <= 12
    )


def take_request(excluding=None):
    request = current_request()
    if request is None or request["id"] == excluding or not request_is_current(request):
        return None
    if current_request() == request:
        REQUEST_PATH.unlink(missing_ok=True)
        return request
    return None


def follow(address, trigger, request):
    close_at = None
    while (panel := attached_panels().get(address)) is not None:
        next_request = take_request(request["id"])
        if next_request is not None:
            if next_request["tab"] == request["tab"]:
                request = next_request
                trigger = next_request["cursor"]
                close_at = None
                continue
            panel_command("panel-close")
            return next_request
        if in_hover_region(hypr("cursorpos"), trigger, panel):
            close_at = None
            sleep(POINTER_POLL_INTERVAL)
            continue

        now = monotonic()
        if close_at is None:
            close_at = now + CLOSE_DELAY
        remaining = close_at - now
        if remaining <= 0:
            panel_command("panel-close")
            return take_request(request["id"])
        sleep(min(POINTER_POLL_INTERVAL, remaining))


def open_from_hover(request):
    tab = request["tab"]
    try:
        trigger = hypr("cursorpos")
    except (OSError, ValueError, subprocess.SubprocessError):
        return None

    if not request_is_current(request):
        return None

    # Let the previous attached layer disappear before positioning the next tab.
    deadline = monotonic() + 0.7
    while attached_panels() and monotonic() < deadline:
        sleep(POINTER_POLL_INTERVAL)
    if attached_panels():
        return None

    with calendar_position(tab):
        if not request_is_current(request):
            return None
        panel_command("panel-open", tab)
        deadline = monotonic() + 0.5
        while monotonic() < deadline:
            panels = attached_panels()
            if len(panels) == 1:
                return follow(next(iter(panels)), trigger, request)
            sleep(0.04)
    return None


def main(tab):
    try:
        request = {"id": uuid4().hex, "tab": tab, "cursor": hypr("cursorpos"), "created": monotonic()}
        with NamedTemporaryFile(mode="w", dir=RUNTIME_DIR, delete=False) as temporary:
            temporary_path = Path(temporary.name)
            json.dump(request, temporary)
        temporary_path.replace(REQUEST_PATH)
        with LOCK_PATH.open("a") as lock:
            deadline = monotonic() + 1.5
            while True:
                try:
                    fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
                    break
                except BlockingIOError:
                    if monotonic() >= deadline or current_request() != request:
                        return
                    sleep(POINTER_POLL_INTERVAL)
            clear_calendar_override()
            if current_request() != request:
                return
            REQUEST_PATH.unlink(missing_ok=True)
            while request is not None:
                request = open_from_hover(request)
            # A request may have arrived just as the current panel closed.
            request = take_request()
            while request is not None:
                request = open_from_hover(request)
    except (OSError, ValueError, subprocess.SubprocessError) as error:
        print(f"Centro de control al pasar el ratón: {error}", flush=True)


def stop(signum, _frame):
    raise SystemExit(128 + signum)


if __name__ == "__main__":
    signal.signal(signal.SIGTERM, stop)
    tab = sys.argv[1] if len(sys.argv) > 1 else "home"
    if tab in {"home", "calendar", "audio", "media", "notifications", "weather"}:
        main(tab)
