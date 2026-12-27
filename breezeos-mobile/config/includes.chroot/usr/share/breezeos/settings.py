import subprocess
import gi
gi.require_version("Gtk", "3.0")
from gi.repository import Gtk

class Settings(Gtk.Window):
    def __init__(self):
        Gtk.Window.__init__(self, title="BreezeOS Settings")
        self.set_default_size(520, 520)
        self.set_border_width(22)
        self.set_position(Gtk.WindowPosition.CENTER)
        root = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=12)
        self.add(root)
        title = Gtk.Label()
        title.set_markup("<span size='xx-large' weight='bold'>BreezeOS Settings</span>")
        title.set_xalign(0)
        root.pack_start(title, False, False, 8)
        subtitle = Gtk.Label(label="Manage your device")
        subtitle.set_xalign(0)
        root.pack_start(subtitle, False, False, 8)
        actions = [
            ("Software Updates", ["/usr/bin/python3", "/usr/share/breezeos/software-updates.py"]),
            ("Internet & Wi-Fi", ["nm-connection-editor"]),
            ("Bluetooth", ["blueman-manager"]),
            ("Display", ["xfce4-display-settings"]),
            ("Sound", ["pavucontrol"]),
            ("Users & Accounts", ["/usr/bin/python3", "/usr/share/breezeos/users.py"]),
            ("Advanced Settings", ["xfce4-settings-manager"])
        ]
        for label, command in actions:
            button = Gtk.Button(label=label)
            button.set_size_request(-1, 48)
            button.connect("clicked", self.launch, command)
            root.pack_start(button, False, False, 0)
    def launch(self, button, command):
        try:
            subprocess.Popen(command)
        except Exception as error:
            dialog = Gtk.MessageDialog(transient_for=self, flags=0, message_type=Gtk.MessageType.ERROR, buttons=Gtk.ButtonsType.OK, text=str(error))
            dialog.run()
            dialog.destroy()

window = Settings()
window.show_all()
Gtk.main()
