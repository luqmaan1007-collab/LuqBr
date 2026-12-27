import gi, subprocess, pwd, re
gi.require_version("Gtk","3.0")
from gi.repository import Gtk

class Users(Gtk.Window):
    def __init__(self):
        super().__init__(title="BreezeOS • Users & Accounts")
        self.set_default_size(440,420)
        self.set_border_width(22)
        box=Gtk.Box(orientation=Gtk.Orientation.VERTICAL,spacing=12)
        self.add(box)
        title=Gtk.Label()
        title.set_markup("<span size='xx-large' weight='bold'>Users & Accounts</span>")
        title.set_xalign(0)
        box.pack_start(title,False,False,0)
        box.pack_start(Gtk.Label(label="Create a separate local account for another person."),False,False,0)
        self.user=Gtk.Entry(placeholder_text="New username")
        box.pack_start(self.user,False,False,0)
        self.password=Gtk.Entry()
        self.password.set_placeholder_text("Password (at least 8 characters)")
        self.password.set_visibility(False)
        box.pack_start(self.password,False,False,0)
        self.confirm=Gtk.Entry()
        self.confirm.set_placeholder_text("Confirm password")
        self.confirm.set_visibility(False)
        box.pack_start(self.confirm,False,False,0)
        btn=Gtk.Button(label="Create account")
        btn.connect("clicked",self.create)
        box.pack_start(btn,False,False,8)
        self.status=Gtk.Label()
        self.status.set_line_wrap(True)
        box.pack_start(self.status,False,False,0)
        listing=Gtk.Label(label="Existing local users: "+", ".join(u.pw_name for u in pwd.getpwall() if u.pw_uid>=1000 and u.pw_uid<60000))
        listing.set_line_wrap(True)
        listing.set_xalign(0)
        box.pack_start(listing,False,False,8)
        self.show_all()
    def create(self,button):
        name=self.user.get_text().strip()
        pw=self.password.get_text()
        if not re.fullmatch(r"[a-z_][a-z0-9_-]{0,31}",name):
            self.status.set_text("Use 1–32 lowercase letters, numbers, _ or -. Start with a letter or _.")
            return
        if len(pw)<8 or len(pw)>256 or pw!=self.confirm.get_text():
            self.status.set_text("Passwords must match and contain at least 8 characters.")
            return
        result=subprocess.run(["pkexec","/usr/local/sbin/breeze-useradd",name],input=pw+"\n",text=True,capture_output=True)
        if result.returncode==0:
            self.status.set_text("Account created. The user can now sign in from the BreezeOS login screen.")
            self.user.set_text(""); self.password.set_text(""); self.confirm.set_text("")
        else:
            self.status.set_text(result.stderr.strip() or "Account creation was cancelled or failed.")
Users()
Gtk.main()
