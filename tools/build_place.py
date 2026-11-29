"""Build a Roblox .rbxlx place from the Rojo project's src/ folder (mirrors default.project.json)."""
import sys
from pathlib import Path
from xml.sax.saxutils import escape

src = Path(sys.argv[1])
out = Path(sys.argv[2])
ref = 0


def nref():
    global ref
    ref += 1
    return f"RBX{ref}"


def cdata(text):
    return "<![CDATA[" + text.replace("]]>", "]]]]><![CDATA[>") + "]]>"


def item(cls, name, children=(), props=""):
    return (
        f'<Item class="{cls}" referent="{nref()}"><Properties>'
        f'<string name="Name">{escape(name)}</string>{props}</Properties>'
        + "".join(children)
        + "</Item>"
    )


def script(cls, name, path, children=()):
    return item(cls, name, children, f'<ProtectedString name="Source">{cdata(path.read_text("utf-8"))}</ProtectedString>')


def folder_children(d):
    """Map a src folder: *.luau -> ModuleScript, subfolders -> Folder (init files handled by caller)."""
    kids = []
    for p in sorted(d.iterdir()):
        if p.is_dir():
            kids.append(item("Folder", p.name, folder_children(p)))
        elif p.suffix == ".luau" and not p.name.startswith("init."):
            kids.append(script("ModuleScript", p.stem, p))
    return kids


def part(cls, name, size, pos, color, extra=""):
    sx, sy, sz = size
    x, y, z = pos
    r, g, b = color
    cf = f'<CoordinateFrame name="CFrame"><X>{x}</X><Y>{y}</Y><Z>{z}</Z>' + "".join(
        f"<R{i}{j}>{1 if i == j else 0}</R{i}{j}>" for i in range(3) for j in range(3)
    ) + "</CoordinateFrame>"
    props = (
        cf
        + f'<Vector3 name="size"><X>{sx}</X><Y>{sy}</Y><Z>{sz}</Z></Vector3>'
        + '<bool name="Anchored">true</bool><bool name="Locked">true</bool>'
        + f'<Color3uint8 name="Color3uint8">{(255 << 24) | (r << 16) | (g << 8) | b}</Color3uint8>'
        + '<token name="TopSurface">0</token><token name="BottomSurface">0</token>'
        + extra
    )
    return item(cls, name, (), props)


workspace = item(
    "Workspace",
    "Workspace",
    [
        part("Part", "Baseplate", (512, 16, 512), (0, -8, 0), (70, 80, 60)),
        part("SpawnLocation", "SpawnLocation", (12, 1, 12), (0, 0.5, 0), (90, 90, 95)),
        # Barricades so zombies have to path around them
        part("Part", "Barricade", (30, 8, 2), (0, 4, 35), (110, 95, 75)),
        part("Part", "Barricade", (30, 8, 2), (0, 4, -35), (110, 95, 75)),
        part("Part", "Barricade", (2, 8, 30), (35, 4, 0), (110, 95, 75)),
        part("Part", "Barricade", (2, 8, 30), (-35, 4, 0), (110, 95, 75)),
        part("Part", "Crate", (6, 6, 6), (20, 3, 20), (120, 85, 50)),
        part("Part", "Crate", (6, 6, 6), (-20, 3, -20), (120, 85, 50)),
        part("Part", "Crate", (6, 6, 6), (-22, 3, 18), (120, 85, 50)),
        part("Part", "Crate", (6, 6, 6), (22, 3, -18), (120, 85, 50)),
    ],
)
replicated = item("ReplicatedStorage", "ReplicatedStorage", [item("Folder", "Shared", folder_children(src / "shared"))])
server = item(
    "ServerScriptService",
    "ServerScriptService",
    [script("Script", "Server", src / "server" / "init.server.luau", folder_children(src / "server"))],
)
starter_player = item(
    "StarterPlayer",
    "StarterPlayer",
    [
        item(
            "StarterPlayerScripts",
            "StarterPlayerScripts",
            [script("LocalScript", "Client", src / "client" / "init.client.luau", folder_children(src / "client"))],
        )
    ],
)

xml = (
    '<roblox xmlns:xmime="http://www.w3.org/2005/05/xmlmime" '
    'xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" '
    'xsi:noNamespaceSchemaLocation="http://www.roblox.com/roblox.xsd" version="4">'
    + workspace + replicated + server + starter_player
    + "</roblox>"
)
out.write_text(xml, "utf-8")
print("wrote", out, len(xml), "bytes")
