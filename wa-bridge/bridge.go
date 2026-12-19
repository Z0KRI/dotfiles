package main

// El puente que usa la shell. Se conecta al socket del demonio y relevua líneas
// en ambos sentidos: lo que entra por stdin va al demonio, lo que el demonio
// contesta sale por stdout. Igual que blueferry-quickshell-bridge.
//
// Si el demonio no está corriendo, contesta un error a cada línea para que la
// shell no se quede colgada.

import (
	"bufio"
	"encoding/json"
	"io"
	"net"
	"os"
)

func runBridge() {
	conn, err := net.Dial("unix", socketPath())
	if err != nil {
		// Sin demonio: contestar error a cada petición que llegue.
		sc := bufio.NewScanner(os.Stdin)
		sc.Buffer(make([]byte, 0, 64*1024), 1024*1024)
		w := bufio.NewWriter(os.Stdout)
		for sc.Scan() {
			var req request
			json.Unmarshal(sc.Bytes(), &req)
			b, _ := json.Marshal(response{ID: req.ID, OK: false, Error: "el demonio wa-bridge no está corriendo"})
			w.Write(b)
			w.WriteByte('\n')
			w.Flush()
		}
		return
	}
	defer conn.Close()

	done := make(chan struct{}, 2)
	// stdin → socket
	go func() {
		io.Copy(conn, os.Stdin)
		if uc, ok := conn.(*net.UnixConn); ok {
			uc.CloseWrite()
		}
		done <- struct{}{}
	}()
	// socket → stdout
	go func() {
		io.Copy(os.Stdout, conn)
		done <- struct{}{}
	}()
	<-done
}
