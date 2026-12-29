#!/usr/bin/python3
# A plain test window: window.py TITLE
import sys
import gi
gi.require_version("Gtk", "3.0")
from gi.repository import Gdk, Gtk, GLib
GLib.set_prgname("rice-selftest")
Gdk.set_program_class("rice-selftest")
w = Gtk.Window(title=sys.argv[1])
w.set_default_size(500, 300)
w.add(Gtk.Label(label="ML4W self-test - closes by itself"))
w.connect("destroy", Gtk.main_quit)
GLib.timeout_add_seconds(150, Gtk.main_quit)
w.show_all()
Gtk.main()
