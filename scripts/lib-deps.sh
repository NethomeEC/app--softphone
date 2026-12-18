# Funciones comunes de los scripts build-deps-<plataforma>.sh (se incluye con `source`).
#
# Cada plataforma define antes de llamar a estas funciones:
#   PREFIX       destino de instalación (third_party/build/<destino>)
#   WORK         directorio temporal de compilación
#   CMAKE_ARGS   array con los argumentos de toolchain de CMake (sistema, arquitectura, mínimo)
#   EXTRA_PKG_CONFIG_LIBDIR  (opcional) rutas de pkg-config del sistema que también deben verse
#
# Opcionales (Windows, ver build-deps-windows.sh): CMAKE_GENERATOR_NAME (por defecto "Unix Makefiles"),
#   OSSL_WINDOWS=1 (OpenSSL con perl nativo + nmake), OSSL_PERL, PYTHON.
#
# Las librerías se compilan estáticas y sin programas ni tests.
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# Git Bash en Windows: rutas C:/… que entienden tanto bash como cmake, perl y cl.
if command -v cygpath >/dev/null 2>&1; then ROOT="$(cygpath -m "$ROOT")"; fi
source "$ROOT/scripts/versions.env"
SRC="$ROOT/third_party/src"
JOBS="$(getconf _NPROCESSORS_ONLN 2>/dev/null || echo "${NUMBER_OF_PROCESSORS:-4}")"

# Módulos de baresip enlazados en todas las plataformas (además del de audio de cada una).
#   g711, opus  codecs            srtp           SRTP con SDES
#   stun, turn, ice  NAT          auconv, auresamp  conversión de formato y frecuencia
COMMON_MODULES="g711;opus;srtp;stun;turn;ice;auconv;auresamp"

# build_openssl <target de Configure> [opciones extra...]
# Variable opcional OSSL_CFLAGS (p. ej. "-arch x86_64").
build_openssl() {
  local target="$1"; shift
  mkdir -p "$WORK/openssl"
  if [[ -n "${OSSL_WINDOWS:-}" ]]; then
    # MSVC: Configure con perl nativo (Strawberry, no el de MSYS) y nmake. Opciones de nmake con "-": Git Bash
    # convierte "/nologo" en una ruta. Deja libssl.lib y libcrypto.lib;
    # se copian como ssl.lib y crypto.lib, los nombres que enlaza baresip-sys.
    (
      cd "$WORK/openssl"
      "${OSSL_PERL:-perl}" "$SRC/openssl/Configure" "$target" "$@" \
        no-shared no-tests no-apps no-docs no-ui-console no-engine \
        --prefix="$PREFIX" --openssldir="$PREFIX/ssl" --libdir=lib >/dev/null
      nmake -nologo build_libs >"$WORK/openssl-build.log" 2>&1 || { tail -30 "$WORK/openssl-build.log"; exit 1; }
      nmake -nologo install_dev >/dev/null
    )
    cp "$PREFIX/lib/libssl.lib" "$PREFIX/lib/ssl.lib"
    cp "$PREFIX/lib/libcrypto.lib" "$PREFIX/lib/crypto.lib"
    return
  fi
  (
    cd "$WORK/openssl"
    CFLAGS="${OSSL_CFLAGS:-}" "$SRC/openssl/Configure" "$target" "$@" \
      no-shared no-tests no-apps no-docs no-ui-console no-engine \
      --prefix="$PREFIX" --libdir=lib >/dev/null
    make -j"$JOBS" build_libs >/dev/null 2>&1
    make install_dev >/dev/null
  )
}

# cmake_build <nombre> <fuente> [args extra...]
# Con CMAKE_TARGET definido compila sólo ese target y no instala (lo copia el llamante).
cmake_build() {
  local name="$1" src="$2"; shift 2
  # pkg-config sólo debe ver lo compilado para este destino, no lo del host (Homebrew). En Linux se añade
  # EXTRA_PKG_CONFIG_LIBDIR (las rutas del sistema) para encontrar libpulse.
  PKG_CONFIG_LIBDIR="$PREFIX/lib/pkgconfig${EXTRA_PKG_CONFIG_LIBDIR:+:$EXTRA_PKG_CONFIG_LIBDIR}" PKG_CONFIG_PATH="" \
  cmake -S "$src" -B "$WORK/$name" -G "${CMAKE_GENERATOR_NAME:-Unix Makefiles}" "${CMAKE_ARGS[@]}" \
    -DCMAKE_BUILD_TYPE=Release -DCMAKE_INSTALL_PREFIX="$PREFIX" -DCMAKE_INSTALL_LIBDIR=lib \
    -DCMAKE_PREFIX_PATH="$PREFIX" -DCMAKE_FIND_ROOT_PATH="$PREFIX" \
    -DCMAKE_POSITION_INDEPENDENT_CODE=ON -DBUILD_SHARED_LIBS=OFF "$@" \
    >"$WORK/$name-configure.log" 2>&1 || { tail -30 "$WORK/$name-configure.log"; return 1; }
  cmake --build "$WORK/$name" -j"$JOBS" ${CMAKE_TARGET:+--target "$CMAKE_TARGET"} \
    >"$WORK/$name-build.log" 2>&1 \
    || { grep -E "error|Error" "$WORK/$name-build.log" | head -30; return 1; }
  [[ -n "${CMAKE_TARGET:-}" ]] || cmake --install "$WORK/$name" >/dev/null
}

build_opus() {
  cmake_build opus "$SRC/opus" -DOPUS_BUILD_PROGRAMS=OFF -DOPUS_BUILD_TESTING=OFF
}

# Opciones de libre. baresip vuelve a evaluar re-config.cmake al compilar, así que recibe
# exactamente las mismas: si difieren (p. ej. USE_UNIXSOCK), structs como `struct sa` y
# `struct sip_msg` tienen otro tamaño en cada librería y baresip lee mal los mensajes SIP.
set_re_opts() {
  RE_OPTS=(-DUSE_OPENSSL=ON -DOPENSSL_ROOT_DIR="$PREFIX" -DOPENSSL_USE_STATIC_LIBS=TRUE
    -DCMAKE_DISABLE_FIND_PACKAGE_ZLIB=ON -DCMAKE_DISABLE_FIND_PACKAGE_Backtrace=ON)
}

build_re() {
  set_re_opts
  cmake_build re "$SRC/re" -DLIBRE_BUILD_SHARED=OFF -DLIBRE_BUILD_STATIC=ON \
    -DUSE_BFCP=OFF -DUSE_RTMP=OFF -DUSE_PCP=OFF -DCMAKE_EXPORT_COMPILE_COMMANDS=ON "${RE_OPTS[@]}"
  grep -q "USE_OPENSSL" "$WORK/re/CMakeCache.txt" && grep -q "USE_OPENSSL:BOOL=ON" "$WORK/re/CMakeCache.txt" \
    || { echo "libre sin OpenSSL (TLS) para $(basename "$PREFIX")" >&2; return 1; }
}

# build_baresip <módulo de audio...>
build_baresip() {
  set_re_opts
  local modules="$COMMON_MODULES"
  for m in "$@"; do modules="$modules;$m"; done
  # CMAKE_MACOSX_BUNDLE=OFF: en iOS el ejecutable de ejemplo sería un bundle sin destino.
  # Sólo la librería: los ejecutables de ejemplo y tests no enlazan en iOS/Android.
  CMAKE_TARGET=baresip cmake_build baresip "$SRC/baresip" -DSTATIC=ON -DMODULES="$modules" -DCMAKE_MACOSX_BUNDLE=OFF \
    -Dre_DIR="$PREFIX/lib/cmake/re" "${RE_OPTS[@]}"
  # Abortar si falta un módulo imprescindible (p. ej. Opus o el de audio no detectados).
  local detected
  detected="$(grep -o 'MODULES_DETECTED=.*' "$WORK/baresip-configure.log" | head -1)"
  for m in opus srtp "$@"; do
    [[ ";${detected#MODULES_DETECTED=};" == *";$m;"* ]] \
      || { echo "baresip sin el módulo $m para $(basename "$PREFIX") ($detected)" >&2; return 1; }
  done
  if [[ -f "$WORK/baresip/libbaresip.a" ]]; then
    cp "$WORK/baresip/libbaresip.a" "$PREFIX/lib/"
  else
    # MSVC: el nombre y la carpeta varían según el generador; se instala como baresip.lib (lo que enlaza
    # baresip-sys). Igual con libre (re.lib).
    local lib
    lib="$(find "$WORK/baresip" -maxdepth 3 -iname '*baresip*.lib' | head -1)"
    [[ -n "$lib" ]] || { echo "no se encontró la librería de baresip:" >&2; find "$WORK/baresip" -maxdepth 2 -name '*.lib' >&2; return 1; }
    cp "$lib" "$PREFIX/lib/baresip.lib"
    if [[ ! -f "$PREFIX/lib/re.lib" ]]; then
      lib="$(find "$PREFIX/lib" -maxdepth 1 -iname '*re*.lib' ! -iname '*baresip*' | head -1)"
      [[ -n "$lib" ]] && cp "$lib" "$PREFIX/lib/re.lib"
    fi
    ls "$PREFIX/lib"
  fi
  cp "$SRC/baresip/include/baresip.h" "$PREFIX/include/"
  # Guardamos las -D con las
  # que se compiló baresip: el shim debe usar las mismas (afectan al layout de structs).
  # Además comprueba que libre y baresip usan las mismas -D de libre (HAVE_*, USE_*).
  "${PYTHON:-python3}" - "$WORK/baresip/compile_commands.json" "$WORK/re/compile_commands.json" \
    "$PREFIX/lib/baresip-defines.txt" <<'PY'
import json, os, shlex, sys

def defines(path, suffix):
    cmds = json.load(open(path))
    cmd = next(c for c in cmds if c["file"].replace("\\", "/").endswith(suffix))
    # En Windows las rutas llevan "\\": shlex en modo no-POSIX para no comérselas.
    args = cmd.get("arguments") or shlex.split(cmd["command"], posix=os.name != "nt")
    # -DFOO (clang/gcc) o /DFOO (MSVC).
    return [a[2:] for a in args if a.startswith(("-D", "/D"))]

skip = ("VERSION=", "VER_MAJOR=", "VER_MINOR=", "VER_PATCH=", "MOD_PATH=", "SHARE_PATH=")
bs = [d for d in defines(sys.argv[1], "src/ua.c") if not d.startswith(skip)]
re_ = defines(sys.argv[2], "src/main/main.c")
key = lambda d: d.startswith(("HAVE_", "USE_"))
diff = set(filter(key, bs)) ^ set(filter(key, re_))
if diff:
    sys.exit("libre y baresip compilados con -D distintas: " + " ".join(sorted(diff)))
open(sys.argv[3], "w").write("\n".join(bs) + "\n")
PY
}
