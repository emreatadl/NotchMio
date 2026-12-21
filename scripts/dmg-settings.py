import os

format = "UDZO"
files = [os.environ.get("NOTARIZED_APP") or "build/NotchMio.app"]
symlinks = {"Applications": "/Applications"}
icon_locations = {"NotchMio.app": (154, 171), "Applications": (466, 171)}
window_rect = ((180, 170), (620, 330))
background = "build/install.png"
icon = "Resources/AppIcon.icns"
icon_size = 104
text_size = 13
default_view = "icon-view"
show_toolbar = False
show_status_bar = False
show_pathbar = False
show_sidebar = False
