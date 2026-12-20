#!/usr/bin/env bash
set -euo pipefail

# Instala SOLO OpenCode v1.19.6 (sin paquetes extra). Pensado para WSL Ubuntu y Google Cloud Shell.
VERSION="1.19.6"
INSTALL_DIR="${HOME}/.opencode/bin"
NPM_REGISTRY="https://registry.npmjs.org"
ADD_PATH=false

usage() {
  cat <<'EOF'
Uso: install-opencode-1.19.6.sh [--add-path] [-h|--help]
  --add-path   Añade ~/.opencode/bin al PATH en tu rc (idempotente, marcado # opencode)
  -h, --help   Muestra esta ayuda
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --add-path) ADD_PATH=true; shift ;;
    -h|--help) usage; exit 0 ;;
    *) echo "Opción desconocida: $1" >&2; usage >&2; exit 1 ;;
  esac
done

for cmd in curl tar uname mktemp grep; do
  command -v "$cmd" >/dev/null 2>&1 || { echo "Error: se requiere '$cmd'." >&2; exit 1; }
done

raw_os=$(uname -s)
case "$raw_os" in
  Linux*) os="linux" ;;
  *) echo "Error: SO no soportado: $raw_os (solo Linux/WSL/Cloud Shell)." >&2; exit 1 ;;
esac

arch=$(uname -m)
case "$arch" in
  x86_64|amd64) arch="x64" ;;
  aarch64|arm64) arch="arm64" ;;
  *) echo "Error: arquitectura no soportada: $arch" >&2; exit 1 ;;
esac

target="${os}-${arch}"

# Variante musl (Alpine). Ubuntu/Cloud Shell son glibc.
is_musl=false
if [ -f /etc/alpine-release ]; then
  is_musl=true
elif command -v ldd >/dev/null 2>&1 && ldd --version 2>&1 | grep -qi musl; then
  is_musl=true
fi

# Variante baseline para x64 sin AVX2 (CPUs antiguas).
needs_baseline=false
if [ "$arch" = "x64" ] && [ -r /proc/cpuinfo ] && ! grep -qi avx2 /proc/cpuinfo 2>/dev/null; then
  needs_baseline=true
fi

if [ "$needs_baseline" = "true" ]; then
  target="${target}-baseline"
fi
if [ "$is_musl" = "true" ]; then
  target="${target}-musl"
fi

package="opencode-${target}"
filename="${package}-${VERSION}.tgz"
url="${NPM_REGISTRY}/${package}/-/${filename}"

tmp_dir=$(mktemp -d "${TMPDIR:-/tmp}/opencode-install.XXXXXX")
cleanup() { rm -rf "$tmp_dir"; }
trap cleanup EXIT INT TERM

echo "Instalando opencode ${VERSION} (${target})..."
http_status=$(curl -sL -o /dev/null -w "%{http_code}" "$url" || true)
if [ "$http_status" != "200" ]; then
  echo "Error: no se encontró el paquete ${package}@${VERSION} (HTTP ${http_status})." >&2
  echo "URL: $url" >&2
  exit 1
fi

curl -fsSL "$url" -o "$tmp_dir/$filename"
tar -xzf "$tmp_dir/$filename" -C "$tmp_dir"

bin_src="$tmp_dir/package/bin/opencode"
if [ ! -f "$bin_src" ]; then
  echo "Error: el tarball no contiene package/bin/opencode." >&2
  exit 1
fi

mkdir -p "$INSTALL_DIR"
install -m 0755 "$bin_src" "$INSTALL_DIR/opencode"

# Comprobación de versión (sin instalar nada más).
installed="$("$INSTALL_DIR/opencode" --version 2>/dev/null || true)"
installed="${installed##* }"
installed="${installed#v}"
if [ "$installed" != "$VERSION" ]; then
  echo "Error: versión instalada '$installed' distinta de la esperada '$VERSION'." >&2
  exit 1
fi

add_to_path() {
  local config_file="$1"
  local command="$2"
  [ -f "$config_file" ] || return 0
  [ -w "$config_file" ] || return 0
  if grep -Fqx "# opencode" "$config_file"; then
    return 0
  fi
  printf '\n# opencode\n%s\n' "$command" >> "$config_file"
  echo "PATH añadido en $config_file"
}

if [ "$ADD_PATH" = "true" ]; then
  current_shell=$(basename "${SHELL:-bash}")
  case "$current_shell" in
    zsh)
      config_files="${ZDOTDIR:-$HOME}/.zshrc ${ZDOTDIR:-$HOME}/.zshenv $HOME/.zshrc"
      cmd='export PATH="$HOME/.opencode/bin:$PATH"'
      ;;
    fish)
      config_files="$HOME/.config/fish/config.fish"
      cmd='fish_add_path $HOME/.opencode/bin'
      ;;
    *)
      config_files="$HOME/.bashrc $HOME/.bash_profile $HOME/.profile"
      cmd='export PATH="$HOME/.opencode/bin:$PATH"'
      ;;
  esac
  added=false
  for f in $config_files; do
    if [ -f "$f" ]; then
      add_to_path "$f" "$cmd"
      added=true
      break
    fi
  done
  if [ "$added" = "false" ]; then
    target_rc="$HOME/.profile"
    printf '\n# opencode\n%s\n' "$cmd" >> "$target_rc"
    echo "PATH añadido en $target_rc"
  fi
else
  case ":${PATH}:" in
    *":$INSTALL_DIR:"*) ;;
    *) echo "Añade al PATH (opcional): export PATH=\"$INSTALL_DIR:\$PATH\"" ;;
  esac
fi

echo "OK: opencode $("$INSTALL_DIR/opencode" --version) instalado en $INSTALL_DIR/opencode"
