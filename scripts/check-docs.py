"""Check local Markdown links, screenshots and paths on case-insensitive Macs too."""
import os
import re
import subprocess
from pathlib import Path
from urllib.parse import unquote, urlsplit

os.chdir(Path(__file__).resolve().parent.parent)
tracked = set(subprocess.check_output(["git", "ls-files", "-z"], text=True).split("\0"))
targets = tracked | {str(parent) for name in tracked for parent in Path(name).parents}
broken = []
count = 0
for source in sorted(tracked):
    if not source.endswith(".md") and source != "llms.txt":
        continue
    text = re.sub(r"```.*?```", "", Path(source).read_text(), flags=re.S)
    for link in re.findall(r'(?:\]\(|(?:href|src)=")([^)" ]+)', text):
        url = urlsplit(link)
        path = unquote(url.path)
        if url.netloc == "github.com" and re.match(r"^/CassioRoos/Foldbar/(blob|tree)/main/", path):
            target = path.split("/", 5)[5]
        elif url.scheme or url.netloc:
            continue
        else:
            target = os.path.normpath(os.path.join(os.path.dirname(source), path)) if path else source
        count += 1
        if target not in targets or not Path(target).exists():
            broken.append(f"{source} -> {link}")
        elif url.fragment and target.endswith(".md"):
            headings = re.findall(r"^#+ (.+)$", Path(target).read_text(), re.M)
            anchors = {re.sub(r"[^\w -]", "", h.lower()).replace(" ", "-") for h in headings}
            if unquote(url.fragment) not in anchors:
                broken.append(f"{source} -> {link}")
for name in tracked:
    if name.endswith(".swift") and "/" not in name:
        broken.append(f"Move {name} into Sources/Foldbar, Tests, scripts or packaging")
if broken:
    raise SystemExit("\n".join(broken))
print(f"Checked {count} local documentation links and the Swift source layout")
