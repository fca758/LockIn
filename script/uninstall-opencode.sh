#!/usr/bin/env bash
set -euo pipefail

# Desinstala OpenCode y elimina su rastro (binario, datos, config, cache, estado y PATH añadido).
# Seguro e idempotente: solo toca rutas de OpenCode.

INSTALL_DIR="${HOME}/.opencode/bin"
REMOVED=()

note_removed() { REMOVED+=("$1"); }

# 1) Parar servicio en segundo plano si el binario existe (best-effort, sin fallar).
stop_service() {
  local bin=""
  if [ -x "$INSTALL_DIR/opencode" ]; then
    bin="$INSTALL_DIR/opencode"
  elif command -v opencode >/dev/null 2>&1; then
    bin="$(command -v opencode)"
  fi
  if [ -n "$bin" ]; then
    "$bin" service stop >/dev/null 2>&1 || true
    "$bin" service set disabled true >/dev/null 2>&1 || true
  fi
  # matar procesos residuales del propio usuario que apunten al binario de opencode
  if command -v pkill >/dev/null 2>&1; then
    pkill -u "$(id -u)" -f "$HOME/.opencode/bin/opencode" >/dev/null 2>&1 || true
  fi
}

# 2) Eliminar rutas solo si son exactamente de OpenCode.
safe_rm() {
  local path="$1"
  [ -e "$path" ] || [ -L "$path" ] || return 0
  case "$path" in
    "$HOME/.opencode"|"$HOME/.opencode/"*| \
    "$HOME/.config/opencode"|"$HOME/.config/opencode/"*| \
    "$HOME/.local/share/opencode"|"$HOME/.local/share/opencode/"*| \
    "$HOME/.cache/opencode"|"$HOME/.cache/opencode/"*| \
    "$HOME/.local/state/opencode"|"$HOME/.local/state/opencode/"*)
      rm -rf -- "$path"
      note_removed "$path"
      ;;
    *)
      echo "Aviso: se omitió ruta no reconocida: $path" >&2
      ;;
  esac
}

# 3) Limpiar líneas de PATH añadidas por el instalador (marcador '# opencode').
clean_rc() {
  local file="$1"
  [ -f "$file" ] || return 0
  [ -w "$file" ] || return 0
  grep -Eq '(^# opencode$|\.opencode/bin)' "$file" || return 0

  local tmp
  tmp=$(mktemp "${TMPDIR:-/tmp}/opencode-rc.XXXXXX")
  awk '
    BEGIN { skip_next=0 }
    /^# opencode$/ { skip_next=1; next }
    skip_next==1 && ($0 ~ /opencode\/bin/ || $0 ~ /fish_add_path.*opencode/) { skip_next=0; next }
    { skip_next=0; print }
  ' "$file" > "$tmp"

  # Solo reemplazar si cambió.
  if ! cmp -s "$file" "$tmp"; then
    cat "$tmp" > "$file"
    note_removed "PATH limpiado en $file"
  fi
  rm -f "$tmp"
}

echo "Desinstalando OpenCode..."
stop_service

# Binario y directorio de instalación.
safe_rm "$HOME/.opencode"

# Datos/config/cache/estado (XDG + valores por defecto).
XDG_CONFIG_HOME="${XDG_CONFIG_HOME:-$HOME/.config}"
XDG_DATA_HOME="${XDG_DATA_HOME:-$HOME/.local/share}"
XDG_CACHE_HOME="${XDG_CACHE_HOME:-$HOME/.cache}"
XDG_STATE_HOME="${XDG_STATE_HOME:-$HOME/.local/state}"

safe_rm "$XDG_CONFIG_HOME/opencode"
safe_rm "$XDG_DATA_HOME/opencode"
safe_rm "$XDG_CACHE_HOME/opencode"
safe_rm "$XDG_STATE_HOME/opencode"

# Por si XDG apuntaba a otro sitio pero también quedaron las rutas por defecto.
safe_rm "$HOME/.config/opencode"
safe_rm "$HOME/.local/share/opencode"
safe_rm "$HOME/.cache/opencode"
safe_rm "$HOME/.local/state/opencode"

# Limpiar rc files comunes.
for rc in \
  "$HOME/.bashrc" "$HOME/.bash_profile" "$HOME/.profile" \
  "$HOME/.zshrc" "$HOME/.zshenv" \
  "${ZDOTDIR:-$HOME}/.zshrc" "${ZDOTDIR:-$HOME}/.zshenv" \
  "$HOME/.config/fish/config.fish" \
  "$XDG_CONFIG_HOME/bash/.bashrc" "$XDG_CONFIG_HOME/bash/.bash_profile" \
  "$XDG_CONFIG_HOME/zsh/.zshrc" "$XDG_CONFIG_HOME/zsh/.zshenv"
do
  clean_rc "$rc"
done

if [ ${#REMOVED[@]} -eq 0 ]; then
  echo "No se encontró rastro de OpenCode."
else
  echo "Eliminado:"
  for r in "${REMOVED[@]}"; do
    echo " - $r"
  done
fi

# Confirmación final.
if [ -e "$HOME/.opencode" ] || [ -e "$HOME/.config/opencode" ] || [ -e "$HOME/.local/share/opencode" ] || [ -e "$HOME/.cache/opencode" ] || [ -e "$HOME/.local/state/opencode" ]; then
  echo "Aviso: quedan rutas de OpenCode; revisa manualmente." >&2
  exit 1
fi

echo "OK: OpenCode desinstalado sin rastro conocido."
