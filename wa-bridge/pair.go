package main

// Imprime el QR de vinculación en la terminal. Le pide al demonio el código
// actual por el socket y lo dibuja con caracteres de bloque.

import (
	"bufio"
	"encoding/json"
	"fmt"
	"net"
	"os"
	"time"

	qrcode "github.com/skip2/go-qrcode"
)

func runPair() {
	conn, err := net.Dial("unix", socketPath())
	if err != nil {
		fmt.Fprintln(os.Stderr, "el demonio no está corriendo. Arráncalo con: systemctl --user start wa-bridge")
		os.Exit(1)
	}
	defer conn.Close()

	// Pedir el QR, reintentando un poco por si el demonio aún no generó código.
	for intento := 0; intento < 20; intento++ {
		res, err := ask(conn, request{ID: 1, Method: "qr"})
		if err != nil {
			fmt.Fprintf(os.Stderr, "error: %v\n", err)
			os.Exit(1)
		}
		var qr qrResult
		remarshal(res.Result, &qr)

		switch qr.State {
		case "paired":
			fmt.Println("Esta computadora ya está vinculada.")
			return
		case "waiting":
			q, err := qrcode.New(qr.Code, qrcode.Low)
			if err == nil {
				fmt.Println(q.ToSmallString(false))
				fmt.Println("Escanéalo: WhatsApp › Ajustes › Dispositivos vinculados › Vincular un dispositivo.")
				return
			}
		}
		// Reabrir la conexión en cada intento (la respondimos y cerramos).
		conn.Close()
		time.Sleep(500 * time.Millisecond)
		conn, err = net.Dial("unix", socketPath())
		if err != nil {
			fmt.Fprintln(os.Stderr, "se perdió la conexión con el demonio")
			os.Exit(1)
		}
	}
	fmt.Fprintln(os.Stderr, "no hay un QR disponible todavía; revisa que el demonio esté corriendo")
}

func ask(conn net.Conn, req request) (response, error) {
	b, _ := json.Marshal(req)
	if _, err := conn.Write(append(b, '\n')); err != nil {
		return response{}, err
	}
	sc := bufio.NewScanner(conn)
	sc.Buffer(make([]byte, 0, 64*1024), 1024*1024)
	if !sc.Scan() {
		return response{}, fmt.Errorf("sin respuesta del demonio")
	}
	var res response
	if err := json.Unmarshal(sc.Bytes(), &res); err != nil {
		return response{}, err
	}
	return res, nil
}

// Pequeño truco para pasar de interface{} (JSON genérico) a una struct.
func remarshal(in, out interface{}) {
	b, _ := json.Marshal(in)
	json.Unmarshal(b, out)
}
