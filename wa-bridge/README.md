# wa-bridge

Vincula esta computadora como un dispositivo de WhatsApp (el mismo mecanismo
que WhatsApp Web) usando la librería whatsmeow, para poder **responder
WhatsApp desde la isla**.

Ojo: whatsmeow es un cliente NO oficial. Vincularlo va contra los Términos de
WhatsApp y existe un riesgo (normalmente bajo) de que bloqueen el número. Lo
usas bajo tu propio criterio.

## Qué hace

- `wa-bridge` (sin argumentos): el **demonio**. Mantiene la conexión con
  WhatsApp, convierte cada mensaje entrante en una notificación de escritorio
  (cae en tu isla, como las demás), y escucha un socket para enviar respuestas
  y listar chats.
- `wa-bridge bridge`: el **puente** que usa la shell. Lee JSON por líneas en
  stdin y responde por stdout, hablando con el demonio por su socket. Es el
  equivalente de `blueferry-quickshell-bridge`.
- `wa-bridge pair`: imprime el QR en la terminal para vincular (equivalente a
  escanearlo desde Ajustes).

## Vincular

1. Arranca el demonio: `systemctl --user start wa-bridge`
2. `wa-bridge pair` y escanea el QR desde el iPhone:
   WhatsApp → Ajustes → Dispositivos vinculados → Vincular un dispositivo.
   (El QR también se guarda como PNG en `$XDG_DATA_HOME/wa-bridge/qr.png`.)
3. Al vincular, la sesión queda guardada y el demonio reconecta solo.

## Build

Necesitas Go (`pacman -S go`). La primera compilación baja las dependencias de
whatsmeow, así que tarda un poco.

    ./build.sh
    systemctl --user enable --now wa-bridge
    wa-bridge pair     # escanea el QR

`build.sh` compila e instala el binario en `~/.local/bin/wa-bridge` y el
servicio de usuario en `~/.config/systemd/user/`. Con `./build.sh -s` solo
compila aquí sin instalar.

## Si `go build` se queja (notas de versión)

Este código no se pudo compilar en el entorno donde se escribió (sin acceso al
proxy de módulos de Go), así que está contra la API actual de whatsmeow pero sin
probar. whatsmeow fue moviendo varios métodos a recibir `context.Context` como
primer argumento; si tu versión difiere, el compilador señalará la línea exacta.
Lo más probable que haya que ajustar en `daemon.go`:

- `container.GetFirstDevice(ctx)` — en versiones viejas era sin `ctx`.
- `a.client.GetGroupInfo(ctx, jid)` — idem.
- `a.client.Store.Contacts.GetContact(ctx, jid)` — idem.
- `sqlstore.New(ctx, "sqlite", dsn, log)` — en versiones viejas era sin `ctx`.

El driver de SQLite es `modernc.org/sqlite` (Go puro, sin cgo), registrado como
`"sqlite"`. Si prefieres `mattn/go-sqlite3`, cambia el import y usa `"sqlite3"`.

Si algo no compila, pásame el error y lo corrijo.
