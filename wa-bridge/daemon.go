package main

// El demonio: conecta con WhatsApp, convierte cada mensaje en notificación y
// atiende el socket.

import (
	"context"
	"fmt"
	"os"
	"os/signal"
	"strings"
	"sync"
	"syscall"
	"time"

	qrcode "github.com/skip2/go-qrcode"
	"go.mau.fi/whatsmeow"
	waE2E "go.mau.fi/whatsmeow/proto/waE2E"
	"go.mau.fi/whatsmeow/store/sqlstore"
	"go.mau.fi/whatsmeow/types"
	"go.mau.fi/whatsmeow/types/events"
	waLog "go.mau.fi/whatsmeow/util/log"
	"google.golang.org/protobuf/proto"
)

type app struct {
	client   *whatsmeow.Client
	notifier *notifier

	mu      sync.Mutex
	recent  map[string]*thread // jid -> chat visto
	qrCode  string             // QR por escanear ("" si ya está vinculado)
	qrState string             // "paired" | "waiting" | "unavailable"
}

func runDaemon() {
	ctx := context.Background()

	dbLog := waLog.Stdout("db", "WARN", true)
	dsn := "file:" + storePath() + "?_pragma=foreign_keys(1)&_pragma=busy_timeout(5000)"
	container, err := sqlstore.New(ctx, "sqlite", dsn, dbLog)
	if err != nil {
		fmt.Fprintf(os.Stderr, "no pude abrir la sesión: %v\n", err)
		os.Exit(1)
	}

	device, err := container.GetFirstDevice(ctx)
	if err != nil {
		fmt.Fprintf(os.Stderr, "no pude leer el dispositivo: %v\n", err)
		os.Exit(1)
	}

	a := &app{
		client:  whatsmeow.NewClient(device, waLog.Stdout("wa", "INFO", true)),
		recent:  map[string]*thread{},
		qrState: "unavailable",
	}
	if n, err := newNotifier(); err == nil {
		a.notifier = n
	} else {
		fmt.Fprintf(os.Stderr, "sin D-Bus, no habrá notificaciones: %v\n", err)
	}

	a.client.AddEventHandler(a.onEvent)

	// Vinculado o no: si no hay sesión, se pide el QR; si la hay, se conecta.
	if a.client.Store.ID == nil {
		go a.pairLoop(ctx)
	} else {
		a.qrState = "paired"
		if err := a.client.Connect(); err != nil {
			fmt.Fprintf(os.Stderr, "no pude conectar: %v\n", err)
		}
	}

	go a.serve(ctx)

	// Esperar a Ctrl-C / systemd stop.
	sig := make(chan os.Signal, 1)
	signal.Notify(sig, syscall.SIGINT, syscall.SIGTERM)
	<-sig
	a.client.Disconnect()
}

// Pide el QR y espera a que lo escanees. Al vincular, whatsmeow guarda la
// sesión y la próxima vez se entra por la rama de arriba.
func (a *app) pairLoop(ctx context.Context) {
	qrChan, err := a.client.GetQRChannel(ctx)
	if err != nil {
		fmt.Fprintf(os.Stderr, "no pude pedir el QR: %v\n", err)
		return
	}
	if err := a.client.Connect(); err != nil {
		fmt.Fprintf(os.Stderr, "no pude conectar para vincular: %v\n", err)
		return
	}

	for evt := range qrChan {
		switch evt.Event {
		case "code":
			a.setQR(evt.Code)
			_ = qrcode.WriteFile(evt.Code, qrcode.Medium, 512, qrPNGPath())
			fmt.Fprintln(os.Stderr, "escanea el QR: wa-bridge pair  (o Ajustes › WhatsApp)")
		case "success":
			a.clearQR()
			fmt.Fprintln(os.Stderr, "vinculado")
		case "timeout":
			a.clearQR()
			fmt.Fprintln(os.Stderr, "el QR caducó; reinicia para generar otro")
		}
	}
}

func (a *app) setQR(code string) {
	a.mu.Lock()
	a.qrCode, a.qrState = code, "waiting"
	a.mu.Unlock()
}

func (a *app) clearQR() {
	a.mu.Lock()
	a.qrCode, a.qrState = "", "paired"
	a.mu.Unlock()
	os.Remove(qrPNGPath())
}

// ── eventos de WhatsApp ────────────────────────────────────────────

func (a *app) onEvent(raw interface{}) {
	switch evt := raw.(type) {
	case *events.Message:
		a.onMessage(evt)
	case *events.LoggedOut:
		fmt.Fprintln(os.Stderr, "la sesión se cerró desde el teléfono; hay que volver a vincular")
		a.mu.Lock()
		a.qrState = "unavailable"
		a.mu.Unlock()
	}
}

func (a *app) onMessage(evt *events.Message) {
	// Lo propio no se notifica; lo vacío (una reacción, un recibo) tampoco.
	if evt.Info.IsFromMe {
		return
	}
	text := messageText(evt.Message)
	if text == "" {
		return
	}

	chat := evt.Info.Chat
	name := a.chatName(evt)

	a.mu.Lock()
	a.recent[chat.String()] = &thread{
		Key:     chat.String(),
		Name:    name,
		IsGroup: evt.Info.IsGroup,
		Last:    time.Now().Unix(),
	}
	a.mu.Unlock()

	// En un grupo, el resumen es el grupo y el cuerpo lleva quién habló, como
	// en el iPhone. En un chat directo, el resumen es la persona.
	summary, body := name, text
	if evt.Info.IsGroup {
		body = senderShort(evt) + ": " + text
	}
	if a.notifier != nil {
		a.notifier.message(summary, body)
	}
}

// El nombre que se enseña del chat. Para un chat directo: el nombre guardado en
// contactos, si no el que anuncia el teléfono (push name), y si no el número.
// Para un grupo: el nombre del grupo.
func (a *app) chatName(evt *events.Message) string {
	if evt.Info.IsGroup {
		if info, err := a.client.GetGroupInfo(context.Background(), evt.Info.Chat); err == nil && info.Name != "" {
			return info.Name
		}
		return "Grupo"
	}

	if c, err := a.client.Store.Contacts.GetContact(context.Background(), evt.Info.Sender); err == nil {
		if c.FullName != "" {
			return c.FullName
		}
		if c.FirstName != "" {
			return c.FirstName
		}
		if c.PushName != "" {
			return c.PushName
		}
	}
	if evt.Info.PushName != "" {
		return evt.Info.PushName
	}
	return "+" + evt.Info.Sender.User
}

func senderShort(evt *events.Message) string {
	if evt.Info.PushName != "" {
		return evt.Info.PushName
	}
	return "+" + evt.Info.Sender.User
}

func messageText(m *waE2E.Message) string {
	if m == nil {
		return ""
	}
	if t := m.GetConversation(); t != "" {
		return t
	}
	if ext := m.GetExtendedTextMessage(); ext != nil {
		return ext.GetText()
	}
	return ""
}

// ── enviar (lo que pide la isla al responder) ──────────────────────

func (a *app) send(jidStr, text string) error {
	jid, err := types.ParseJID(jidStr)
	if err != nil {
		return fmt.Errorf("JID inválido: %w", err)
	}
	if strings.TrimSpace(text) == "" {
		return fmt.Errorf("mensaje vacío")
	}
	_, err = a.client.SendMessage(context.Background(), jid, &waE2E.Message{
		Conversation: proto.String(text),
	})
	return err
}

// Los chats vistos, del más reciente al más viejo.
func (a *app) threads(limit int) []*thread {
	a.mu.Lock()
	defer a.mu.Unlock()

	out := make([]*thread, 0, len(a.recent))
	for _, t := range a.recent {
		out = append(out, t)
	}
	// Orden simple por recencia (pocas entradas).
	for i := 0; i < len(out); i++ {
		for j := i + 1; j < len(out); j++ {
			if out[j].Last > out[i].Last {
				out[i], out[j] = out[j], out[i]
			}
		}
	}
	if limit > 0 && len(out) > limit {
		out = out[:limit]
	}
	return out
}

func (a *app) status() statusResult {
	a.mu.Lock()
	state := a.qrState
	a.mu.Unlock()

	res := statusResult{Paired: state == "paired"}
	if id := a.client.Store.ID; id != nil {
		res.Paired = true
		res.JID = id.String()
	}
	res.Connected = a.client.IsConnected()
	res.Name = a.client.Store.PushName
	return res
}

func (a *app) qr() qrResult {
	a.mu.Lock()
	defer a.mu.Unlock()
	res := qrResult{State: a.qrState, Code: a.qrCode}
	if a.qrCode != "" {
		res.PNG = qrPNGPath()
	}
	return res
}
