package main

import (
	"os"
	"path/filepath"
)

// Dónde viven las cosas. Se respeta XDG; si no hay variables, se usan las rutas
// de siempre bajo el home.

func dataDir() string {
	base := os.Getenv("XDG_DATA_HOME")
	if base == "" {
		base = filepath.Join(os.Getenv("HOME"), ".local", "share")
	}
	dir := filepath.Join(base, "wa-bridge")
	os.MkdirAll(dir, 0o700)
	return dir
}

func runtimeDir() string {
	base := os.Getenv("XDG_RUNTIME_DIR")
	if base == "" {
		base = os.TempDir()
	}
	dir := filepath.Join(base, "wa-bridge")
	os.MkdirAll(dir, 0o700)
	return dir
}

// La base de datos de la sesión (claves del dispositivo vinculado). Mientras
// exista y sea válida, no hace falta volver a escanear el QR.
func storePath() string {
	return filepath.Join(dataDir(), "session.db")
}

// El socket por el que el puente (y la shell) le piden cosas al demonio.
func socketPath() string {
	return filepath.Join(runtimeDir(), "bridge.sock")
}

// El QR de vinculación, guardado también como PNG para poder enseñarlo en
// Ajustes.
func qrPNGPath() string {
	return filepath.Join(dataDir(), "qr.png")
}
