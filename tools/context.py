"""Local read-only Godot symbol index. Python 3.9+. No dependencies."""
import argparse, pathlib, re, subprocess
p = argparse.ArgumentParser()
p.add_argument("pattern", help="regex for GDScript identifiers or lines")
p.add_argument("--root", default=".")
p.add_argument("--limit", type=int, default=24)
p.add_argument("--calls", action="store_true", help="also match method bodies")
a = p.parse_args()
root = pathlib.Path(a.root).resolve()
try:
    pattern = re.compile(a.pattern, re.I)
except re.error as e:
    p.error(str(e))
if not (root / "project.godot").is_file():
    p.error("Set --root to the Godot project folder")
def git(*args):
    try:
        return subprocess.check_output(["git", "-C", str(root), *args], stderr=subprocess.DEVNULL).decode().strip()
    except (OSError, subprocess.CalledProcessError):
        return "?"
print("HEAD", git("rev-parse", "--short", "HEAD"))
print("Working tree", "unknown" if (s := git("status", "--porcelain")) == "?" else str(len(s.splitlines()))+" changes")
count = 0
for path in sorted(root.rglob("*.gd")):
    rel = path.relative_to(root)
    if any(d.startswith(".") for d in rel.parts) or not path.resolve().is_relative_to(root):
        continue
    for i, line in enumerate(path.read_text(encoding="utf-8-sig",errors="replace").splitlines(),1):
        if not a.calls and not re.match(r"^(static +)?(func|class_name|signal|const|var|enum|class)\s",line):
            continue
        if pattern.search(line):
            count += 1
            if count <= min(100,max(1,a.limit)):
                print(f"{rel}:{i} {line.strip()[:140]}")
print("Total matches",count)
