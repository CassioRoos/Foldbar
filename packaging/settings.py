# Settings for dmgbuild. The Finder window uses the same point size on Retina displays.
from pathlib import Path

app = Path(defines["app"])
files = [str(app)]
symlinks = {"Applications": "/Applications"}
icon = str(app / "Contents/Resources/Foldbar.icns")
background = defines["background"]
format = "UDZO"
window_rect = ((140, 140), (620, 330))
icon_size = 112
text_size = 14
icon_locations = {"Foldbar.app": (150, 154), "Applications": (470, 154)}
