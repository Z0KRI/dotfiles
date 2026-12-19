#!/usr/bin/env bash
# Compila wa-bridge y lo deja listo como servicio de usuario.
#
#   ./build.sh         compila e instala en ~/.local/bin + systemd user
#   ./build.sh -s      solo compila (deja ./wa-bridge aquí, no instala)
#
# Necesita Go (pacman -S go). Baja las dependencias de whatsmeow la primera vez,
# así que la primera compilación tarda un poco.
set -euo pipefail

cd "$(dirname "$0")"

echo "==> go mod tidy (resuelve whatsmeow y demás; la 1a vez tarda)"
go mod tidy

echo "==> compilando"
go build -trimpath -o wa-bridge .

if [[ "${1:-}" == "-s" ]]; then
	echo "==> listo: ./wa-bridge (no instalado)"
	exit 0
fi

echo "==> instalando en ~/.local/bin"
install -Dm755 wa-bridge "$HOME/.local/bin/wa-bridge"

echo "==> instalando el servicio de usuario"
install -Dm644 wa-bridge.service "$HOME/.config/systemd/user/wa-bridge.service"
systemctl --user daemon-reload

cat <<'MSG'

==> listo.

  1) Arranca el demonio:
       systemctl --user enable --now wa-bridge
  2) Vincula esta computadora:
       wa-bridge pair
     y escanea el QR desde el iPhone
     (WhatsApp › Ajustes › Dispositivos vinculados › Vincular un dispositivo).

Asegúrate de que ~/.local/bin esté en tu PATH.
MSG
