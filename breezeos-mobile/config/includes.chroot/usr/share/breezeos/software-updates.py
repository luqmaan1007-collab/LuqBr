import subprocess
import threading
import gi
gi.require_version("Gtk", "3.0")
from gi.repository import Gtk, GLib

class Updates(Gtk.Window):
    def __init__(self):
        Gtk.Window.__init__(self, title="BreezeOS Software Updates")
        self.set_default_size(620, 440)
        self.set_border_width(18)
        self.set_position(Gtk.WindowPosition.CENTER)
        root = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=12)
        self.add(root)
        title = Gtk.Label()
        title.set_markup("<span size='xx-large' weight='bold'>Software Updates</span>")
        title.set_xalign(0)
        root.pack_start(title, False, False, 0)
        self.status = Gtk.Label(label="Check for available updates.")
        self.status.set_xalign(0)
        root.pack_start(self.status, False, False, 0)
        scroll = Gtk.ScrolledWindow()
        scroll.set_vexpand(True)
        self.log = Gtk.TextView()
        self.log.set_editable(False)
        self.log.set_cursor_visible(False)
        self.log.get_buffer().set_text("BreezeOS uses Debian package updates.\n")
        scroll.add(self.log)
        root.pack_start(scroll, True, True, 0)
        buttons = Gtk.Box(spacing=10)
        self.check = Gtk.Button(label="Check for updates")
        self.install = Gtk.Button(label="Install updates")
        self.install.set_sensitive(False)
        close = Gtk.Button(label="Close")
        self.check.connect("clicked", self.check_updates)
        self.install.connect("clicked", self.install_updates)
        close.connect("clicked", lambda *_: self.destroy())
        buttons.pack_start(self.check, True, True, 0)
        buttons.pack_start(self.install, True, True, 0)
        buttons.pack_start(close, True, True, 0)
        root.pack_start(buttons, False, False, 0)

    def append(self, value):
        buffer = self.log.get_buffer()
        buffer.insert(buffer.get_end_iter(), value)
        mark = buffer.create_mark(None, buffer.get_end_iter(), False)
        self.log.scroll_to_mark(mark, 0.0, True, 0.0, 1.0)

    def execute(self, command, finished):
        self.check.set_sensitive(False)
        self.install.set_sensitive(False)
        self.status.set_text("Working…")
        def worker():
            try:
                process = subprocess.Popen(command, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, bufsize=1)
                for line in process.stdout:
                    GLib.idle_add(self.append, line)
                code = process.wait()
                GLib.idle_add(finished, code)
            except Exception as error:
                GLib.idle_add(self.append, str(error) + "\n")
                GLib.idle_add(finished, 1)
        threading.Thread(target=worker, daemon=True).start()

    def check_updates(self, *_):
        self.append("\nChecking package repositories…\n")
        def done(code):
            self.check.set_sensitive(True)
            if code == 0:
                result = subprocess.run(["apt", "list", "--upgradable"], capture_output=True, text=True)
                lines = [line for line in result.stdout.splitlines()[1:] if line.strip()]
                count = len(lines)
                self.status.set_text(str(count) + " update(s) available." if count else "BreezeOS is up to date.")
                self.install.set_sensitive(count > 0)
                self.append("\n" + str(count) + " update(s) available.\n")
            else:
                self.status.set_text("Update check failed. See details above.")
        self.execute(["pkexec", "apt-get", "update"], done)

    def install_updates(self, *_):
        dialog = Gtk.MessageDialog(transient_for=self, flags=0, message_type=Gtk.MessageType.QUESTION, buttons=Gtk.ButtonsType.YES_NO, text="Install available updates?")
        dialog.format_secondary_text("Packages will be upgraded using Debian's package manager. You may be asked for your administrator password.")
        answer = dialog.run()
        dialog.destroy()
        if answer != Gtk.ResponseType.YES:
            return
        self.append("\nInstalling updates…\n")
        def done(code):
            self.check.set_sensitive(True)
            self.status.set_text("Updates installed." if code == 0 else "Update installation failed. See details above.")
            self.install.set_sensitive(False)
        self.execute(["pkexec", "apt-get", "upgrade", "-y"], done)

window = Updates()
window.show_all()
Gtk.main()
