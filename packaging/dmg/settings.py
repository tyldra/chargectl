# How Finder shows the disk image: read by dmgbuild, which scripts/disk-image.sh runs.
# The icons stand at the two ends of the charge bar that background.tiff draws.
app = defines["app"]  # noqa: F821

files = [app]
symlinks = {"Applications": "/Applications"}
format = "UDZO"
filesystem = "HFS+"

background = defines["background"]  # noqa: F821
window_rect = ((240, 180), (660, 440))
default_view = "icon-view"
show_toolbar = False
show_sidebar = False
show_status_bar = False
show_tab_view = False
show_pathbar = False

arrange_by = None
icon_size = 128
text_size = 13
icon_locations = {
    "Chargectl.app": (148, 236),
    "Applications": (512, 236),
    # Out of sight for people who have Finder show hidden files.
    ".background.tiff": (148, 1200),
    ".DS_Store": (308, 1200),
    ".fseventsd": (468, 1200),
    ".Trashes": (628, 1200),
}
