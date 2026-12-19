package main

// El protocolo entre la shell y el demonio: una petición JSON por línea, una
// respuesta JSON por línea. Igual de forma que el de BlueFerry, para que
// WaBridge.qml y PhoneBridge.qml se parezcan.
//
// Peticiones (de la shell):
//   {"id":1,"method":"status","args":{}}
//   {"id":2,"method":"qr","args":{}}
//   {"id":3,"method":"threads","args":{"limit":30}}
//   {"id":4,"method":"send","args":{"jid":"52...@s.whatsapp.net","text":"hola"}}
//
// Respuestas (del demonio):
//   {"id":1,"ok":true,"result":{...}}
//   {"id":1,"ok":false,"error":"..."}

type request struct {
	ID     int                    `json:"id"`
	Method string                 `json:"method"`
	Args   map[string]interface{} `json:"args"`
}

type response struct {
	ID     int         `json:"id"`
	OK     bool        `json:"ok"`
	Result interface{} `json:"result,omitempty"`
	Error  string      `json:"error,omitempty"`
}

// Lo que "threads" devuelve por chat. `key` es el JID: la clave real a la que
// se envía. `name` es como se verá en la notificación, para poder emparejar por
// nombre igual que hace Phone.reply con los SMS.
type thread struct {
	Key     string `json:"key"`
	Name    string `json:"name"`
	IsGroup bool   `json:"is_group"`
	Last    int64  `json:"last"`
}

// Lo que "status" devuelve.
type statusResult struct {
	Paired    bool   `json:"paired"`
	Connected bool   `json:"connected"`
	Name      string `json:"name"`
	JID       string `json:"jid"`
}

// Lo que "qr" devuelve. `state` es "paired" (ya vinculado), "waiting" (hay un
// código que escanear) o "unavailable" (todavía no hay código). `code` es la
// cadena del QR para dibujarlo; `png` es la ruta al PNG ya generado.
type qrResult struct {
	State string `json:"state"`
	Code  string `json:"code"`
	PNG   string `json:"png"`
}
