import gi, subprocess, os, datetime
gi.require_version("Gtk", "3.0")
from gi.repository import Gtk, Gdk, GLib

CSS = b"""
window { background: linear-gradient(145deg,#10182b,#263d61); color: #fff; }
.header { background: rgba(255,255,255,.13); border-radius: 22px; padding: 14px; }
.tile { background: rgba(255,255,255,.16); border: 1px solid rgba(255,255,255,.22); border-radius: 22px; padding: 14px; color: white; }
.tile:hover { background: rgba(255,255,255,.27); }
.subtle { color: #d7e4ff; }
.dock { background: rgba(255,255,255,.18); border-radius: 26px; padding: 10px; }
button { outline: none; }
"""
provider = Gtk.CssProvider()
provider.load_from_data(CSS)
Gtk.StyleContext.add_provider_for_screen(Gdk.Screen.get_default(), provider, Gtk.STYLE_PROVIDER_PRIORITY_APPLICATION)

def run(cmd):
    try:
        subprocess.Popen(cmd)
    except Exception as e:
        dialog = Gtk.MessageDialog(transient_for=win, flags=0, message_type=Gtk.MessageType.ERROR, buttons=Gtk.ButtonsType.OK, text=str(e))
        dialog.run()
        dialog.destroy()

win = Gtk.Window(title="BreezeOS")
win.fullscreen()
win.set_decorated(False)
win.connect("destroy", Gtk.main_quit)
root = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=14)
root.set_margin_top(22); root.set_margin_bottom(18); root.set_margin_start(22); root.set_margin_end(22)
win.add(root)
status = Gtk.Box(spacing=10)
clock = Gtk.Label()
clock.set_markup("<span foreground='white' weight='bold'>BreezeOS</span>")
status.pack_start(clock, False, False, 4)
power_status = Gtk.Label(label="Battery status unavailable")
power_status.set_xalign(1)
status.pack_end(power_status, False, False, 4)

def update_power_status():
    import glob
    label = "Battery unavailable"
    for supply in glob.glob("/sys/class/power_supply/*"):
        try:
            with open(supply + "/type") as stream:
                supply_type = stream.read().strip()
            if supply_type != "Battery":
                continue
            with open(supply + "/status") as stream:
                state = stream.read().strip()
            capacity_path = supply + "/capacity"
            capacity = ""
            if os.path.exists(capacity_path):
                with open(capacity_path) as stream:
                    capacity = " " + stream.read().strip() + "%"
            if state == "Charging":
                label = "⚡ Charging" + capacity
            elif state == "Full":
                label = "🔋 Full"
            elif state == "Discharging":
                label = "🔋" + capacity
            else:
                label = "🔋 " + state + capacity
            break
        except (OSError, IOError):
            continue
    power_status.set_text(label)
    return True

update_power_status()
GLib.timeout_add_seconds(15, update_power_status)
root.pack_start(status, False, False, 0)
hero = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=6)
hero.get_style_context().add_class("header")
hello = Gtk.Label()
hello.set_markup("<span foreground='white' size='xx-large' weight='bold'>Hello, " + GLib.markup_escape_text(os.getenv("USER","User")) + "</span>")
hello.set_xalign(0)
hero.pack_start(hello, False, False, 0)
date = Gtk.Label(label=datetime.datetime.now().strftime("%A, %d %B"))
date.get_style_context().add_class("subtle"); date.set_xalign(0)
hero.pack_start(date, False, False, 0)
root.pack_start(hero, False, False, 0)
grid = Gtk.Grid(column_spacing=12, row_spacing=12)
apps = [
("🌐","Browser",["firefox-esr"]),
("▦","Breeze Store",["/usr/bin/python3","/usr/share/breezeos/store.py"]),
("▣","Files",["thunar"]),
("▧","Photos",["ristretto"]),
("◉","Camera",["guvcview"]),
("⚙","Settings",["/usr/bin/python3","/usr/share/breezeos/settings.py"]),
("⬆","Software Updates",["/usr/bin/python3","/usr/share/breezeos/software-updates.py"]),
("♙","Users & Accounts",["/usr/bin/python3","/usr/share/breezeos/users.py"]),
("⌁","Internet",["nm-connection-editor"]),
("ᛒ","Bluetooth",["blueman-manager"]),
("▤","Terminal",["xfce4-terminal"]),
("◫","Display",["xfce4-display-settings"]),
("♫","Sound",["pavucontrol"]),
("⌕","Downloads",["thunar","/home/"+os.getenv("USER","user")+"/Downloads"])
]
for i,(symbol,name,cmd) in enumerate(apps):
    button=Gtk.Button()
    button.get_style_context().add_class("tile")
    box=Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=8)
    icon=Gtk.Label(label=symbol); icon.set_markup("<span foreground='white' size='xx-large'>"+symbol+"</span>")
    label=Gtk.Label(label=name); label.get_style_context().add_class("subtle")
    box.pack_start(icon,False,False,0); box.pack_start(label,False,False,0)
    button.add(box); button.connect("clicked",lambda b,c=cmd: run(c))
    grid.attach(button,i%4,i//4,1,1)
root.pack_start(grid,True,True,0)
dock=Gtk.Box(spacing=8); dock.get_style_context().add_class("dock")
for name,cmd in [("Home",["thunar"]),("Browser",["firefox-esr"]),("Settings",["/usr/bin/python3","/usr/share/breezeos/settings.py"]),("Power",["xfce4-session-logout"]) ]:
    b=Gtk.Button(label=name); b.get_style_context().add_class("tile"); b.connect("clicked",lambda btn,c=cmd: run(c)); dock.pack_start(b,True,True,0)
root.pack_end(dock,False,False,0)
win.show_all()
Gtk.main()
