#!/usr/bin/env python3
"""Instala la configuración de Noctalia para el usuario actual."""
import argparse
import json
import os
from pathlib import Path
import re
import shutil
import stat
from tempfile import NamedTemporaryFile, mkdtemp


FILES = Path(__file__).resolve().parent / "files"
CONNECTORS = re.compile(r"\b(?:HDMI-A-1|DP-1)\b")


def base(kind, default):
    return Path(os.environ.get(f"NOCTALIA_{kind}_HOME")
                or os.environ.get(f"XDG_{kind}_HOME") or Path.home() / default)


def render(source, home, roots, outputs):
    if source.name == "themes.json":
        catalog = json.loads(source.read_text())
        for theme in catalog:
            theme["image"] = str(home / theme["image"])
            theme["preview"] = str(roots["data"] / "plugins" / theme["preview"])
        return (json.dumps(catalog, indent=2, ensure_ascii=False) + "\n").encode()

    if source.suffix == ".toml" or source.name in {
        "z-bar-hover.toml.disabled", "seguir-panel.py", "carrusel.luau",
    }:
        content = CONNECTORS.sub(lambda match: outputs[match[0]], source.read_text())
        content = re.sub(
            r'(?m)^([ \t]*path = )"~/(Pictures/[^"\n]+)"',
            lambda match: match[1] + json.dumps(str(home / match[2]), ensure_ascii=False),
            content,
        )
        return content.encode()

    return source.read_bytes()


def write_file(target, content, mode):
    target.parent.mkdir(parents=True, exist_ok=True)
    with NamedTemporaryFile(dir=target.parent, delete=False) as stream:
        temporary = Path(stream.name)
        try:
            stream.write(content)
            stream.flush()
            temporary.chmod(mode)
            temporary.replace(target)
        finally:
            temporary.unlink(missing_ok=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--primary", help="Conector para la barra y el bloqueo, por ejemplo eDP-1")
    parser.add_argument("--secondary", help="Conector de la segunda pantalla, si la hay")
    parser.add_argument("--dry-run", action="store_true", help="Muestra los destinos sin escribir")
    args = parser.parse_args()
    primary = args.primary or "DP-1"
    secondary = args.secondary or ("NOCTALIA-SECONDARY" if args.primary else "HDMI-A-1")
    if primary == secondary or any(not re.fullmatch(r"[\w-]+", name, re.ASCII) for name in (primary, secondary)):
        parser.error("Indica conectores distintos con letras, números, guiones o guiones bajos.")
    outputs = {"DP-1": primary, "HDMI-A-1": secondary}
    home = Path.home()
    roots = {
        "config": base("CONFIG", ".config") / "noctalia",
        "data": base("DATA", ".local/share") / "noctalia",
        "state": base("STATE", ".local/state") / "noctalia",
        "bin": home / ".local/bin",
        "pictures": home / "Pictures",
        "hypr": Path(os.environ.get("XDG_CONFIG_HOME") or home / ".config") / "hypr/config",
    }

    changes = []
    for group, root in roots.items():
        folder = FILES / group
        for source in sorted(folder.rglob("*")):
            if not source.is_file():
                continue
            relative = source.relative_to(folder)
            target = root / relative
            content = render(source, home, roots, outputs)
            mode = stat.S_IMODE(source.stat().st_mode)
            exists = target.is_symlink() or target.exists()
            if exists and not target.is_file() and not target.is_symlink():
                parser.error(f"El destino no es un archivo: {target}")
            if exists and not target.is_symlink():
                if target.read_bytes() == content and stat.S_IMODE(target.stat().st_mode) == mode:
                    continue
            changes.append((target, group, relative, content, mode, exists))

    if not changes:
        print("El perfil ya está instalado.")
        return

    if args.dry_run:
        for target, _, _, _, _, exists in changes:
            print(f"{'Respaldar y reemplazar' if exists else 'Crear'}  {target}")
        return

    backup = None
    if any(change[-1] for change in changes):
        backup_root = roots["state"].parent / "noctalia-dotfiles-backups"
        backup_root.mkdir(parents=True, exist_ok=True)
        backup = Path(mkdtemp(prefix="instalacion-", dir=backup_root))
        for target, group, relative, _, _, exists in changes:
            if exists:
                saved = backup / group / relative
                saved.parent.mkdir(parents=True, exist_ok=True)
                shutil.copy2(target, saved, follow_symlinks=False)
        print(f"Copia de seguridad en {backup}", flush=True)

    for target, _, _, content, mode, _ in changes:
        write_file(target, content, mode)
    (home / "Pictures/Capturas").mkdir(parents=True, exist_ok=True)
    print(f"Perfil instalado en {roots['config']} ({len(changes)} archivos).")


if __name__ == "__main__":
    main()
