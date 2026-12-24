"""
Gemini Burn for Windows 11 — Native Floating Desktop Widget (Edge WebView2 + System Tray).
"""

from __future__ import annotations

import json
import os
import socket
import sys
import threading
import webbrowser
from pathlib import Path

# Resolve gemini-burn-widget both from source and from PyInstaller bundle
if getattr(sys, "frozen", False) and hasattr(sys, "_MEIPASS"):
    _WIDGET_ROOT = Path(sys._MEIPASS) / "gemini-burn-widget"
else:
    _WIDGET_ROOT = Path(__file__).resolve().parent.parent / "gemini-burn-widget"

if str(_WIDGET_ROOT) not in sys.path:
    sys.path.insert(0, str(_WIDGET_ROOT))

import pystray
import webview
from PIL import Image, ImageDraw
from gemini_burn import server

STATE_DIR = Path.home() / ".gemini-burn"
STATE_PATH = STATE_DIR / "win_state.json"
RUN_KEY = r"Software\Microsoft\Windows\CurrentVersion\Run"
APP_REG_NAME = "GeminiBurn"


def find_available_port(preferred: int = 5678, span: int = 6) -> int:
    for port in range(preferred, preferred + span):
        with socket.socket(socket.AF_INET, socket.SOCK_STREAM) as s:
            try:
                s.bind(("127.0.0.1", port))
                return port
            except OSError:
                continue
    return preferred


def load_state() -> dict:
    default = {"on_top": False, "width": 720, "height": 345}
    try:
        if STATE_PATH.is_file():
            data = json.loads(STATE_PATH.read_text(encoding="utf-8"))
            if isinstance(data, dict):
                default.update(data)
    except Exception:
        pass
    return default


def save_state(state: dict) -> None:
    try:
        STATE_DIR.mkdir(parents=True, exist_ok=True)
        STATE_PATH.write_text(json.dumps(state, indent=2), encoding="utf-8")
    except Exception:
        pass


def get_autostart_enabled() -> bool:
    if sys.platform != "win32":
        return False
    try:
        import winreg

        with winreg.OpenKey(winreg.HKEY_CURRENT_USER, RUN_KEY, 0, winreg.KEY_READ) as key:
            winreg.QueryValueEx(key, APP_REG_NAME)
            return True
    except OSError:
        return False


def set_autostart_enabled(enabled: bool) -> bool:
    if sys.platform != "win32":
        return False
    try:
        import winreg

        with winreg.OpenKey(winreg.HKEY_CURRENT_USER, RUN_KEY, 0, winreg.KEY_SET_VALUE) as key:
            if enabled:
                if getattr(sys, "frozen", False):
                    cmd = f'"{sys.executable}"'
                else:
                    cmd = f'"{sys.executable}" "{Path(__file__).resolve()}"'
                winreg.SetValueEx(key, APP_REG_NAME, 0, winreg.REG_SZ, cmd)
            else:
                try:
                    winreg.DeleteValue(key, APP_REG_NAME)
                except FileNotFoundError:
                    pass
        return enabled
    except OSError:
        return get_autostart_enabled()


def create_tray_image() -> Image.Image:
    size = 64
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)
    # Rounded emerald circle background
    draw.ellipse((4, 4, size - 4, size - 4), fill=(24, 169, 87, 255))
    # Inner white flame silhouette
    flame = [
        (32, 12),
        (42, 26),
        (46, 38),
        (40, 49),
        (32, 52),
        (24, 49),
        (18, 38),
        (23, 25),
    ]
    draw.polygon(flame, fill=(255, 255, 255, 255))
    draw.ellipse((27, 34, 37, 46), fill=(24, 169, 87, 255))
    return img


class GeminiBurnWinApp:
    def __init__(self) -> None:
        self.state = load_state()
        self.port = find_available_port(5678)
        self.url = f"http://127.0.0.1:{self.port}/desktop"
        self.window: webview.Window | None = None
        self.tray: pystray.Icon | None = None
        self.visible = True
        self._quitting = False

    # Exposed to JS via pywebview js_api
    def hide_to_tray(self) -> None:
        if self.window:
            self.window.hide()
            self.visible = False

    def show_window(self) -> None:
        if self.window:
            self.window.show()
            self.visible = True

    def toggle_window(self) -> None:
        if self.visible:
            self.hide_to_tray()
        else:
            self.show_window()

    def get_on_top(self) -> bool:
        return bool(self.state.get("on_top", False))

    def toggle_on_top(self) -> bool:
        new_val = not bool(self.state.get("on_top", False))
        self.state["on_top"] = new_val
        save_state(self.state)
        if self.window:
            self.window.on_top = new_val
        return new_val

    def quit_app(self) -> None:
        self._quitting = True
        if self.tray:
            try:
                self.tray.stop()
            except Exception:
                pass
        if self.window:
            try:
                self.window.destroy()
            except Exception:
                pass
        os._exit(0)

    def _on_closing(self) -> bool:
        if self._quitting:
            return True
        # Intercept window close -> minimize to tray instead of quitting
        self.hide_to_tray()
        return False

    def _start_tray(self) -> None:
        menu = pystray.Menu(
            pystray.MenuItem("Mostrar / Ocultar Widget", lambda icon, item: self.toggle_window(), default=True),
            pystray.MenuItem(
                "Sempre no topo",
                lambda icon, item: self.toggle_on_top(),
                checked=lambda item: self.get_on_top(),
            ),
            pystray.MenuItem(
                "Iniciar com o Windows",
                lambda icon, item: set_autostart_enabled(not get_autostart_enabled()),
                checked=lambda item: get_autostart_enabled(),
            ),
            pystray.Menu.SEPARATOR,
            pystray.MenuItem("Abrir no Navegador", lambda icon, item: webbrowser.open(self.url)),
            pystray.MenuItem("Sair", lambda icon, item: self.quit_app()),
        )
        self.tray = pystray.Icon("GeminiBurn", create_tray_image(), "Gemini Burn", menu)
        self.tray.run()

    def run(self) -> None:
        # 1. Start local Python telemetry HTTP server in background
        server.start_server(port=self.port, daemon=True)
        server.set_window_controller({
            "hide": self.hide_to_tray,
            "show": self.show_window,
            "toggle": self.toggle_window,
        })

        # 2. Start Windows System Tray icon in daemon thread
        tray_thread = threading.Thread(target=self._start_tray, daemon=True)
        tray_thread.start()

        # 3. Create frameless Edge WebView2 floating widget
        self.window = webview.create_window(
            title="Gemini Burn",
            url=self.url,
            js_api=self,
            width=int(self.state.get("width", 720)),
            height=int(self.state.get("height", 345)),
            min_size=(640, 320),
            resizable=True,
            frameless=True,
            easy_drag=False,
            on_top=self.get_on_top(),
        )
        self.window.events.closing += self._on_closing

        gui_backend = "edgechromium" if sys.platform == "win32" else None
        webview.start(gui=gui_backend, debug=False)


def main() -> None:
    GeminiBurnWinApp().run()


if __name__ == "__main__":
    main()
