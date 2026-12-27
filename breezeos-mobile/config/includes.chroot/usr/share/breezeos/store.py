import gi, subprocess
gi.require_version("Gtk","3.0")
from gi.repository import Gtk

APPS=[
("Google Chrome","com.google.Chrome"),
("Chromium","org.chromium.Chromium"),
("VLC","org.videolan.VLC"),
("GIMP","org.gimp.GIMP"),
("LibreOffice","org.libreoffice.LibreOffice"),
("Telegram","org.telegram.desktop"),
("Discord","com.discordapp.Discord"),
("Spotify","com.spotify.Client")
]
class Store(Gtk.Window):
    def __init__(self):
        super().__init__(title="Breeze Store")
        self.set_default_size(520,640)
        self.set_border_width(18)
        root=Gtk.Box(orientation=Gtk.Orientation.VERTICAL,spacing=12)
        self.add(root)
        title=Gtk.Label()
        title.set_markup("<span size='xx-large' weight='bold'>Breeze Store</span>")
        title.set_xalign(0)
        root.pack_start(title,False,False,0)
        subtitle=Gtk.Label(label="Install apps securely from Flathub")
        subtitle.set_xalign(0)
        root.pack_start(subtitle,False,False,0)
        self.status=Gtk.Label(label="Preparing Flathub…")
        self.status.set_xalign(0)
        root.pack_start(self.status,False,False,0)
        scroll=Gtk.ScrolledWindow()
        root.pack_start(scroll,True,True,0)
        listing=Gtk.ListBox()
        listing.set_selection_mode(Gtk.SelectionMode.NONE)
        scroll.add(listing)
        for name,appid in APPS:
            row=Gtk.ListBoxRow()
            line=Gtk.Box(spacing=12)
            line.set_border_width(10)
            label=Gtk.Label(label=name)
            label.set_xalign(0)
            label.set_hexpand(True)
            button=Gtk.Button(label="Install")
            button.connect("clicked",self.install,appid,name)
            line.pack_start(label,True,True,0)
            line.pack_end(button,False,False,0)
            row.add(line)
            listing.add(row)
        self.show_all()
        subprocess.Popen(["flatpak","remote-add","--if-not-exists","--user","flathub","https://flathub.org/repo/flathub.flatpakrepo"])
        self.status.set_text("Flathub is ready. Select an app to install.")
    def install(self,button,appid,name):
        self.status.set_text("Installing "+name+"…")
        process=subprocess.Popen(["flatpak","install","--user","--noninteractive","-y","flathub",appid],stdout=subprocess.PIPE,stderr=subprocess.STDOUT,text=True)
        GLib = __import__("gi.repository",fromlist=["GLib"]).GLib
        def poll():
            code=process.poll()
            if code is None:
                return True
            self.status.set_text(name+" installed." if code==0 else "Install failed. Check the network and Flathub app ID.")
            return False
        GLib.timeout_add(1000,poll)

Store()
Gtk.main()
