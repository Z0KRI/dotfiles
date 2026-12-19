package main

// El servidor del socket: el demonio escucha un socket Unix y atiende las
// peticiones JSON que le manda el puente.

import (
	"bufio"
	"context"
	"encoding/json"
	"net"
	"os"
)

func (a *app) serve(ctx context.Context) {
	path := socketPath()
	os.Remove(path) // por si quedó uno viejo de un arranque anterior
	ln, err := net.Listen("unix", path)
	if err != nil {
		return
	}
	defer ln.Close()
	os.Chmod(path, 0o600)

	go func() {
		<-ctx.Done()
		ln.Close()
	}()

	for {
		conn, err := ln.Accept()
		if err != nil {
			return
		}
		go a.handleConn(conn)
	}
}

func (a *app) handleConn(conn net.Conn) {
	defer conn.Close()
	sc := bufio.NewScanner(conn)
	sc.Buffer(make([]byte, 0, 64*1024), 1024*1024)
	w := bufio.NewWriter(conn)

	for sc.Scan() {
		var req request
		if err := json.Unmarshal(sc.Bytes(), &req); err != nil {
			continue
		}
		res := a.dispatch(req)
		b, _ := json.Marshal(res)
		w.Write(b)
		w.WriteByte('\n')
		w.Flush()
	}
}

func (a *app) dispatch(req request) response {
	ok := func(result interface{}) response {
		return response{ID: req.ID, OK: true, Result: result}
	}
	fail := func(msg string) response {
		return response{ID: req.ID, OK: false, Error: msg}
	}

	switch req.Method {
	case "status":
		return ok(a.status())

	case "qr":
		return ok(a.qr())

	case "threads":
		limit := 30
		if v, isset := req.Args["limit"].(float64); isset {
			limit = int(v)
		}
		return ok(a.threads(limit))

	case "send":
		jid, _ := req.Args["jid"].(string)
		text, _ := req.Args["text"].(string)
		if jid == "" {
			return fail("falta el JID")
		}
		if err := a.send(jid, text); err != nil {
			return fail(err.Error())
		}
		return ok(map[string]bool{"sent": true})

	default:
		return fail("método desconocido: " + req.Method)
	}
}
