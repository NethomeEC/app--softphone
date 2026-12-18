#!/usr/bin/env python3
"""Genera app/assets/licenses/third_party.json: avisos de licencia de lo que va compilado dentro
de la app y no es un paquete de Flutter (de esos se encarga Flutter solo): baresip, libre,
OpenSSL, Opus, el almacén de CAs de Mozilla y los crates de Rust.

La app los registra en LicenseRegistry y salen en Ajustes › Acerca de › Ver licencias. Las
licencias BSD, MIT y Apache exigen incluir el aviso con el binario.

Requisitos: fuentes en third_party/src (scripts/fetch-sources.sh) y los crates ya descargados
(cualquier cargo build). Volver a ejecutar al cambiar versions.env o Cargo.lock.

    python3 scripts/third-party-licenses.py
"""
import json
import os
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "app/assets/licenses/third_party.json"

NATIVE = [
    # (nombre que se muestra, carpeta en third_party/src, archivos de licencia)
    ("baresip", "baresip", ["LICENSE"]),
    ("libre", "re", ["LICENSE"]),
    ("OpenSSL", "openssl", ["LICENSE.txt"]),
    ("Opus", "opus", ["COPYING"]),
]

MOZILLA_CA = """Mozilla CA certificate store (assets/certs/cacert.pem)

The bundle of trusted root certificates is taken from Mozilla's CA certificate program, as
distributed by the curl project (https://curl.se/docs/caextract.html). It is licensed under the
Mozilla Public License, version 2.0: https://mozilla.org/MPL/2.0/
"""

# Texto MIT para crates que la declaran pero no incluyen el archivo en el paquete publicado.
MIT_TEMPLATE = """MIT License

Copyright (c) {holders}

Permission is hereby granted, free of charge, to any person obtaining a copy of this software and
associated documentation files (the "Software"), to deal in the Software without restriction,
including without limitation the rights to use, copy, modify, merge, publish, distribute,
sublicense, and/or sell copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all copies or
substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED, INCLUDING BUT
NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND
NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES
OR OTHER LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN
CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.
"""

# Cuando un crate permite elegir licencia, se incluye el texto de la primera que tenga.
PREFERRED = ["LICENSE-MIT", "LICENSE-MIT.md", "LICENSE.md", "LICENSE", "LICENSE.txt",
             "COPYING", "LICENSE-APACHE", "LICENSE-APACHE.md", "UNLICENSE"]
EXTRA = ["LICENSE-UNICODE", "LICENSE-ZLIB"]


def read(path: Path) -> str:
    return path.read_text(encoding="utf-8", errors="replace").strip() + "\n"


def native_entries():
    out = []
    for name, folder, files in NATIVE:
        base = ROOT / "third_party/src" / folder
        texts = [read(base / f) for f in files if (base / f).exists()]
        if not texts:
            sys.exit(f"falta la licencia de {name} en {base} (¿scripts/fetch-sources.sh?)")
        out.append({"packages": [name], "text": "\n".join(texts)})
    out.append({"packages": ["Mozilla CA certificates"], "text": MOZILLA_CA})
    return out


def crate_entries():
    meta = json.loads(subprocess.check_output(
        ["cargo", "metadata", "--format-version", "1", "--locked"],
        cwd=ROOT / "app/rust",
    ))
    packages = {p["id"]: p for p in meta["packages"]}
    nodes = {n["id"]: n for n in meta["resolve"]["nodes"]}
    # Dependencias normales (no de desarrollo) alcanzables desde el crate de la app.
    seen, stack = set(), [meta["resolve"]["root"]]
    while stack:
        pid = stack.pop()
        if pid in seen:
            continue
        seen.add(pid)
        for dep in nodes[pid]["deps"]:
            if any(k["kind"] is None for k in dep["dep_kinds"]):
                stack.append(dep["pkg"])

    out = []
    for pid in sorted(seen, key=lambda i: (packages[i]["name"], packages[i]["version"])):
        p = packages[pid]
        if p["source"] is None:
            continue  # crates propios (MPL-2.0)
        crate_dir = Path(p["manifest_path"]).parent
        files = [crate_dir / f for f in PREFERRED if (crate_dir / f).exists()][:1]
        files += [crate_dir / f for f in EXTRA if (crate_dir / f).exists()]
        if p.get("license_file"):
            files = [crate_dir / p["license_file"]]
        header = f"{p['name']} {p['version']} — {p['license'] or 'see repository'}"
        if p.get("repository"):
            header += f"\n{p['repository']}"
        body = "\n".join(read(f) for f in files) if files else ""
        if not body and "MIT" in (p["license"] or ""):
            holders = ", ".join(a.split("<")[0].strip() for a in p.get("authors") or [])
            body = MIT_TEMPLATE.format(holders=holders or f"the {p['name']} authors")
        if not body:
            sys.exit(f"{p['name']} {p['version']}: sin archivo de licencia ni MIT; añadir el texto a mano")
        out.append({"packages": [f"{p['name']} (Rust)"], "text": f"{header}\n\n{body}".strip() + "\n"})
    return out


def main():
    entries = native_entries() + crate_entries()
    OUT.parent.mkdir(parents=True, exist_ok=True)
    OUT.write_text(json.dumps(entries, ensure_ascii=False, indent=1) + "\n", encoding="utf-8")
    print(f"{len(entries)} avisos en {OUT.relative_to(ROOT)} ({OUT.stat().st_size // 1024} KiB)")


if __name__ == "__main__":
    os.environ.setdefault("CARGO_TERM_COLOR", "never")
    main()
