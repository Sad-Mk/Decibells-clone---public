"""Run Touro audio event checks in a disposable Godot project.

Requires Python 3, Godot 4.7 and ffmpeg. Only unrelated AudioManager preload
dependencies are replaced with silence; all 48 new Touro WAVs are real.
The game's files and import settings are never modified by this runner.
"""

from pathlib import Path
import os
import re
import shutil
import subprocess
import tempfile
import wave


ROOT = Path(__file__).resolve().parents[2]
GODOT = os.environ.get("GODOT", "godot")
SCRIPTS = [
    "Assets/Scripts/Systems/Audio/AudioManager.gd",
    "Assets/Scripts/Systems/Audio/TouroAudio.gd",
    "Assets/Scripts/Enemies/3D/enemy_hit_feedback.gd",
    *[f"Assets/Scripts/Enemies/3D/touro/{name}.gd" for name in (
        "touro", "touro_efeitos_player", "touro_ondas_pisao",
        "touro_rochas", "touro_tomate",
    )],
]


def main():
    with tempfile.TemporaryDirectory(prefix="decibells-touro-audio-") as folder:
        project = Path(folder)
        for relative in SCRIPTS:
            destination = project / relative
            destination.parent.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(ROOT / relative, destination)
        audio_root = "Assets/Audio/SFX/Enemies/Touro/Novo"
        for source in (ROOT / audio_root).rglob("*.wav"):
            destination = project / source.relative_to(ROOT)
            destination.parent.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(source, destination)
        silent = project / "silent.wav"
        with wave.open(str(silent), "wb") as stream:
            stream.setnchannels(1)
            stream.setsampwidth(2)
            stream.setframerate(44100)
            stream.writeframes(b"\0\0" * 2205)
        silent_mp3 = project / "silent.mp3"
        subprocess.run([
            "ffmpeg", "-v", "error", "-y", "-i", str(silent), str(silent_mp3),
        ], check=True)
        manager = (ROOT / SCRIPTS[0]).read_text(encoding="utf-8")
        for resource in re.findall(r'preload\("(res://[^\"]+)"\)', manager):
            destination = project / resource.removeprefix("res://")
            if destination.exists():
                continue
            if destination.suffix not in (".wav", ".mp3"):
                raise ValueError(f"Unrecognized test dependency: {resource}")
            destination.parent.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(silent_mp3 if destination.suffix == ".mp3" else silent, destination)
        (project / "project.godot").write_text('''config_version=5
[application]
config/name="Touro audio event tests"
[autoload]
Global="*res://MockGlobal.gd"
[rendering]
renderer/rendering_method="gl_compatibility"
[threading]
worker_pool/max_threads=2
[editor]
import/use_multiple_threads=false
''', encoding="utf-8")
        (project / "MockGlobal.gd").write_text(
            'extends Node\nvar save_data: Dictionary = {"weapons": {"ativa": "trompete"}}\n',
            encoding="utf-8",
        )
        shutil.copyfile(Path(__file__).with_name("test_touro_audio.gd"), project / "validate.gd")
        command = [GODOT, "--headless", "--single-threaded-scene", "--audio-driver", "Dummy", "--path", str(project)]
        subprocess.run([*command, "--editor", "--import", "--quit"], check=True)
        result = subprocess.run([*command, "--script", "res://validate.gd"], capture_output=True, text=True)
        print(result.stdout, end="")
        print(result.stderr, end="")
        if result.returncode or "ERROR:" in result.stderr or "0 falhas" not in result.stdout:
            raise SystemExit(result.returncode or 1)


if __name__ == "__main__":
    main()
