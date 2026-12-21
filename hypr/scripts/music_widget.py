import os
import subprocess
import threading
import gi

gi.require_version('Gtk', '3.0')
gi.require_version('GtkLayerShell', '0.1')
from gi.repository import Gtk, GtkLayerShell, GLib

CSS = b"""
window {
    background-color: transparent;
}
.main-card {
    background-color: rgba(18, 19, 26, 0.78);
    border: 1px solid rgba(255, 255, 255, 0.12);
    border-radius: 20px;
    padding: 16px 24px;
}
.title-label {
    color: #cdd6f4;
    font-size: 15px;
    font-weight: bold;
    font-family: 'JetBrainsMono Nerd Font', sans-serif;
}
.artist-label {
    color: #a6adc8;
    font-size: 12px;
    font-family: 'JetBrainsMono Nerd Font', sans-serif;
}
button {
    background: transparent;
    border: none;
    color: #cba6f7;
    font-size: 20px;
    padding: 0 10px;
}
button:hover {
    color: #b4befe;
}
"""

class DesktopMusicWidget(Gtk.Window):
    def __init__(self):
        super().__init__()

        # Inisialisasi Layer Shell (Nempel di desktop layer bottom, anti-tiling)
        GtkLayerShell.init_for_window(self)
        GtkLayerShell.set_layer(self, GtkLayerShell.Layer.BOTTOM)
        GtkLayerShell.set_keyboard_mode(self, GtkLayerShell.KeyboardMode.NONE)

        # Letakkan di pinggir bawah (Bottom), pas di tengah-tengah
        GtkLayerShell.set_anchor(self, GtkLayerShell.Edge.BOTTOM, True)
        GtkLayerShell.set_margin(self, GtkLayerShell.Edge.BOTTOM, 30)

        css_provider = Gtk.CssProvider()
        css_provider.load_from_data(CSS)
        Gtk.StyleContext.add_provider_for_screen(
            self.get_screen(), css_provider, Gtk.STYLE_PROVIDER_PRIORITY_APPLICATION
        )

        self.box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=8)
        self.box.get_style_context().add_class("main-card")
        self.add(self.box)

        # Judul & Artis
        self.lbl_title = Gtk.Label(label="No Media")
        self.lbl_title.set_xalign(0.5)
        self.lbl_title.get_style_context().add_class("title-label")
        self.box.pack_start(self.lbl_title, False, False, 0)

        self.lbl_artist = Gtk.Label(label="")
        self.lbl_artist.set_xalign(0.5)
        self.lbl_artist.get_style_context().add_class("artist-label")
        self.box.pack_start(self.lbl_artist, False, False, 0)

        # Bar Visualizer: Dibuat medium panjang (340px lebar, 54px tinggi)
        self.bars = [3] * 20
        self.darea = Gtk.DrawingArea()
        self.darea.set_size_request(340, 54)
        self.darea.connect("draw", self.on_draw_bars)
        self.box.pack_start(self.darea, False, False, 4)

        # Tombol Kontrol
        btn_box = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=18)
        btn_box.set_halign(Gtk.Align.CENTER)

        btn_prev = Gtk.Button(label="⏮")
        btn_prev.connect("clicked", lambda w: os.system("playerctl previous"))
        btn_box.pack_start(btn_prev, False, False, 0)

        self.btn_play = Gtk.Button(label="▶")
        self.btn_play.connect("clicked", lambda w: os.system("playerctl play-pause"))
        btn_box.pack_start(self.btn_play, False, False, 0)

        btn_next = Gtk.Button(label="⏭")
        btn_next.connect("clicked", lambda w: os.system("playerctl next"))
        btn_box.pack_start(btn_next, False, False, 0)

        self.box.pack_start(btn_box, False, False, 0)

        self.is_playing = False
        GLib.timeout_add(800, self.update_status)
        threading.Thread(target=self.read_cava, daemon=True).start()

    def update_status(self):
        try:
            status = subprocess.check_output(
                ["playerctl", "status"], stderr=subprocess.DEVNULL
            ).decode().strip().lower()
        except:
            status = "stopped"

        if status in ["playing", "paused"]:
            try:
                title = subprocess.check_output(
                    ["playerctl", "metadata", "title"], stderr=subprocess.DEVNULL
                ).decode().strip()
                artist = subprocess.check_output(
                    ["playerctl", "metadata", "artist"], stderr=subprocess.DEVNULL
                ).decode().strip()
            except:
                title, artist = "", ""

            if title:
                if len(title) > 30:
                    title = title[:27] + "..."
                self.lbl_title.set_text(title)
                self.lbl_artist.set_text(artist)

            if status == "playing":
                self.is_playing = True
                self.btn_play.set_label("⏸")
            else:
                self.is_playing = False
                self.btn_play.set_label("▶")
                self.bars = [3] * 20
                self.darea.queue_draw()
        else:
            self.is_playing = False
            self.lbl_title.set_text("No Media")
            self.lbl_artist.set_text("Idle")
            self.btn_play.set_label("▶")
            self.bars = [3] * 20
            self.darea.queue_draw()

        return True

    def read_cava(self):
        cfg = os.path.expanduser("~/.config/cava/widget_cava")
        proc = subprocess.Popen(["cava", "-p", cfg], stdout=subprocess.PIPE, text=True)
        for line in proc.stdout:
            if not self.is_playing:
                continue
            vals = line.strip().split()
            if vals:
                try:
                    self.bars = [int(v) for v in vals[:20]]
                    GLib.idle_add(self.darea.queue_draw)
                except ValueError:
                    pass

    def on_draw_bars(self, widget, cr):
        width = widget.get_allocated_width()
        height = widget.get_allocated_height()
        bar_count = len(self.bars)
        gap = 3
        bar_w = max(4, (width - (gap * (bar_count - 1))) / bar_count)

        for i, val in enumerate(self.bars):
            bar_h = max(3, (val / 100.0) * height)
            x = i * (bar_w + gap)
            y = height - bar_h

            # Warna aksen ungu pastel Catppuccin
            cr.set_source_rgba(0.79, 0.65, 0.97, 0.9)
            cr.rectangle(x, y, bar_w, bar_h)
            cr.fill()

win = DesktopMusicWidget()
win.show_all()
Gtk.main()
