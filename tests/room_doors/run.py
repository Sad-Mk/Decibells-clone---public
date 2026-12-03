"""Run door integration checks with the real room script, GLBs and scene transforms."""
from pathlib import Path
import argparse
import os
import re
import shutil
import subprocess
import tempfile


MODELS = {
    "Sala 2 Saidas Adjacentes.glb": 2,
    "Sala 2 Saidas Opostas.glb": 2,
    "Sala 3 Saidas.glb": 3,
    "Sala 4 Saidas.glb": 4,
    "Sala Grande 2 Saidas Opostas.glb": 2,
    "Sala Grande 4 Saidas.glb": 4,
    "Sala Carcereiro.glb": 2,
}
ROOM_SCRIPT = "Assets/Scripts/Systems/RoomConfig/3D/RMC-3D-ALL.gd"
SPAWN_SCRIPT = "Assets/Scripts/Systems/RoomConfig/3D/enemy_spawn_predefinido.gd"


def prepare(repo: Path, target: Path) -> None:
    def write(path: str, content: str) -> None:
        dest = target / path
        dest.parent.mkdir(parents=True, exist_ok=True)
        dest.write_text(content, encoding="utf-8")

    write("project.godot", 'config_version=5\n[application]\nconfig/name="Door checks"\n'
          '[rendering]\nrenderer/rendering_method="gl_compatibility"\n')
    for name in ["BaralhoCartas", "EspelhosSala", "VitrolaSala"]:
        write(name + ".gd", "class_name " + name + "\nextends RefCounted\n"
              "static func entrar_sala(_room, _body):\n\tpass\n")
    for script in [ROOM_SCRIPT, SPAWN_SCRIPT]:
        write(script, (repo / script).read_text(encoding="utf-8"))
    # Unrelated enemy visuals, UI, audio and torch dependencies are excluded.
    source = (repo / ROOM_SCRIPT).read_text(encoding="utf-8")
    for enemy in re.findall(r'preload\("res://([^\"]+)"\)', source):
        write(enemy, '[gd_scene format=3]\n[node name="Enemy" type="CharacterBody3D"]\n')
    write("test_room_doors.gd", (Path(__file__).parent / "test_room_doors.gd").read_text())
    cases = []
    seen = set()
    for scene in sorted((repo / "Assets/Scenes/3D/Mapa/rooms").rglob("*.tscn")):
        text = scene.read_text(encoding="utf-8")
        model = re.search(r'\[ext_resource[^\n]*path="res://(Assets/Models/[^\"]+\.glb)"[^\n]*id="([^\"]+)"', text)
        if model is None or Path(model[1]).name not in MODELS:
            continue
        path, resource_id = model.groups()
        seen.add(Path(path).name)
        for asset in [path, path + ".import"]:
            dest = target / asset
            dest.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(repo / asset, dest)
        # Keep the exact model, door-marker and collision transforms of every variant.
        chunks = re.split(r'(?=^\[)', text, flags=re.MULTILINE)
        kept = []
        for chunk in chunks:
            header = chunk.splitlines()[0] if chunk else ""
            if header.startswith("[sub_resource"):
                kept.append(chunk)
            elif header.startswith("[node"):
                parent = re.search(r'parent="([^\"]+)"', header)
                name = re.search(r'name="([^\"]+)"', header)[1]
                if parent is None or name in ["Model", "Doors", "PhysicalDoors"] or parent[1].split("/")[0] in ["Model", "Doors", "PhysicalDoors"]:
                    kept.append(chunk)
        trimmed = '[gd_scene format=3]\n\n'
        trimmed += f'[ext_resource type="Script" path="res://{ROOM_SCRIPT}" id="room"]\n'
        trimmed += f'[ext_resource type="PackedScene" path="res://{path}" id="{resource_id}"]\n\n'
        trimmed += "".join(kept)
        trimmed = re.sub(r'script = ExtResource\("[^\"]+"\)', 'script = ExtResource("room")', trimmed)
        # Triggers and one spawn let start_room execute its real delayed combat path.
        trimmed += '\n[node name="CombatArea" type="Area3D" parent="."]\n'
        trimmed += '\n[node name="RoomTrigger" type="Area3D" parent="."]\n'
        trimmed += '\n[node name="SpawnPoints" type="Node3D" parent="."]\n'
        trimmed += '\n[node name="EnemySpawns" type="Node3D" parent="SpawnPoints"]\n'
        trimmed += '\n[node name="EnemySpawn" type="Marker3D" parent="SpawnPoints/EnemySpawns"]\n'
        relative = scene.relative_to(repo).as_posix()
        write(relative, trimmed)
        cases.append((relative, MODELS[Path(path).name]))
    if seen != MODELS.keys() or len(cases) != 16:
        raise RuntimeError(f"Expected seven models and 16 scene variants; got {seen}, {len(cases)}")
    write("cases.json", __import__("json").dumps(cases))


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--godot", default=os.environ.get("GODOT", "godot"))
    parser.add_argument("--keep", type=Path)
    args = parser.parse_args()
    repo = Path(__file__).resolve().parents[2]
    target = args.keep or Path(tempfile.mkdtemp(prefix="decibells-doors-"))
    target.mkdir(parents=True, exist_ok=True)
    try:
        prepare(repo, target)
        for arguments in [["--editor", "--import"], ["--script", "res://test_room_doors.gd", "--quit-after", "100000"]]:
            run = subprocess.run([args.godot, "--headless", "--path", str(target), *arguments],
                                 capture_output=True, text=True, timeout=120)
            print(run.stdout)
            if run.stderr:
                print(run.stderr)
            if run.returncode or "SCRIPT ERROR" in run.stderr or "ERROR:" in run.stderr:
                raise RuntimeError(f"Godot checks failed ({run.returncode})")
            if "--script" in arguments and not re.search(r"DOOR CHECKS: \d+ checks, 0 failures, 16 room variants", run.stdout):
                raise RuntimeError("Godot exited before completing the door checks")
    finally:
        if not args.keep:
            shutil.rmtree(target)


if __name__ == "__main__":
    main()
