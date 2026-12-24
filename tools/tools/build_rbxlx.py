#!/usr/bin/env python3
"""Собирает CombatCore.rbxlx (готовый place-файл) из папки src без Rojo.
Запуск: python3 tools/build_rbxlx.py [--no-tests]
Открывается в Roblox Studio двойным кликом. Те же файлы можно подключить через Rojo (default.project.json)."""
import os
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, "src")
SKIP_TESTS = "--no-tests" in sys.argv

_ref = 0


def next_ref():
    global _ref
    _ref += 1
    return f"RBX{_ref:05d}"


def esc(text):
    return text.replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;")


def cdata(text):
    return "<![CDATA[" + text.replace("]]>", "]]]]><![CDATA[>") + "]]>"


def item(cls, name, inner="", source=None):
    props = f'<string name="Name">{esc(name)}</string>'
    if source is not None:
        props += f'<ProtectedString name="Source">{cdata(source)}</ProtectedString>'
    return f'<Item class="{cls}" referent="{next_ref()}"><Properties>{props}</Properties>{inner}</Item>'


def script_for(path, filename):
    if filename.endswith(".server.luau"):
        cls, name = "Script", filename[: -len(".server.luau")]
    elif filename.endswith(".client.luau"):
        cls, name = "LocalScript", filename[: -len(".client.luau")]
    else:
        cls, name = "ModuleScript", filename[: -len(".luau")]
    with open(path, encoding="utf-8") as f:
        return item(cls, name, source=f.read())


def folder_items(directory):
    out = []
    for filename in sorted(os.listdir(directory)):
        if not filename.endswith(".luau"):
            continue
        if SKIP_TESTS and filename.startswith("Tests"):
            continue
        out.append(script_for(os.path.join(directory, filename), filename))
    return "".join(out)


shared = item("Folder", "Shared", folder_items(os.path.join(SRC, "shared")))
combat = item("Folder", "Combat", folder_items(os.path.join(SRC, "server")))
client = item("Folder", "Client", folder_items(os.path.join(SRC, "client")))

services = [
    item("ReplicatedStorage", "ReplicatedStorage", shared),
    item("ServerScriptService", "ServerScriptService", combat),
    item("StarterPlayer", "StarterPlayer", item("StarterPlayerScripts", "StarterPlayerScripts", client)),
]

header = (
    '<roblox xmlns:xmime="http://www.w3.org/2005/05/xmlmime" '
    'xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" '
    'xsi:noNamespaceSchemaLocation="http://www.roblox.com/roblox.xsd" version="4">'
)
xml = '<?xml version="1.0" encoding="utf-8"?>\n' + header + "".join(services) + "</roblox>\n"

out_path = os.path.join(ROOT, "CombatCore.rbxlx")
with open(out_path, "w", encoding="utf-8") as f:
    f.write(xml)

# Проверка: файл должен быть корректным XML
import xml.etree.ElementTree as ET

tree = ET.parse(out_path)
items = list(tree.getroot().iter("Item"))
scripts = [i for i in items if i.get("class") in ("Script", "LocalScript", "ModuleScript")]
print(f"OK: {out_path}")
print(f"Объектов: {len(items)}, скриптов: {len(scripts)}, размер: {os.path.getsize(out_path) // 1024} КБ")
