package main

// wa-bridge: vincula la PC como dispositivo de WhatsApp (whatsmeow) para poder
// responder desde la isla.
//
// Tres modos, según el primer argumento:
//
//   (ninguno)   el demonio: conecta con WhatsApp, convierte cada mensaje en
//               notificación de escritorio y escucha el socket.
//   bridge      el puente que usa la shell: JSON por líneas en stdin/stdout,
//               hablando con el demonio por el socket. Como
//               blueferry-quickshell-bridge.
//   pair        imprime el QR de vinculación en la terminal.
//
// No compila en este entorno (sin acceso al proxy de módulos de Go); se
// construye en Arch con ./build.sh, que corre `go mod tidy`.

import (
	"fmt"
	"os"
)

func main() {
	mode := ""
	if len(os.Args) > 1 {
		mode = os.Args[1]
	}

	switch mode {
	case "", "run", "daemon":
		runDaemon()
	case "bridge":
		runBridge()
	case "pair":
		runPair()
	default:
		fmt.Fprintf(os.Stderr, "uso: wa-bridge [bridge|pair]\n")
		os.Exit(2)
	}
}
