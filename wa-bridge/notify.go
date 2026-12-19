package main

// Manda una notificación de escritorio por D-Bus. Como qs es el servidor de
// notificaciones, cae en tu isla igual que cualquier otra.
//
// El nombre de la app es "WhatsApp" a propósito: así NotificationTypes la
// clasifica como de escritorio, le pone el icono de WhatsApp y —por ser de
// escritorio y no del iPhone— la marca como respondible. Si el mismo mensaje
// también llega por el iPhone (ANCS), la regla de duplicados se queda con esta.

import (
	"github.com/godbus/dbus/v5"
)

type notifier struct {
	conn *dbus.Conn
	obj  dbus.BusObject
}

func newNotifier() (*notifier, error) {
	conn, err := dbus.SessionBus()
	if err != nil {
		return nil, err
	}
	obj := conn.Object("org.freedesktop.Notifications", "/org/freedesktop/Notifications")
	return &notifier{conn: conn, obj: obj}, nil
}

// sender es el remitente (va en el resumen, como el de BlueFerry); text es el
// mensaje. El resumen y el cuerpo se dejan igual que una notificación de
// WhatsApp normal para que coincidan con la del iPhone y la regla de
// duplicados las una.
func (n *notifier) message(sender, text string) {
	if n == nil || n.obj == nil {
		return
	}

	hints := map[string]dbus.Variant{
		"desktop-entry": dbus.MakeVariant("whatsapp"),
	}

	// app_name="WhatsApp", replaces_id=0, app_icon="whatsapp", summary=sender,
	// body=text, actions=[], hints, expire_timeout=-1 (el servidor decide).
	n.obj.Call("org.freedesktop.Notifications.Notify", 0,
		"WhatsApp", uint32(0), "whatsapp", sender, text,
		[]string{}, hints, int32(-1))
}
