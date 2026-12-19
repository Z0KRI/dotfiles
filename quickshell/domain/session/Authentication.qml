// CASO DE USO: la ventana de la contraseña (el agente de polkit), como la de
// macOS: "Ajustes del Sistema quiere cambiar el idioma y la región del
// sistema. Escribe tu contraseña para permitirlo."
// Reglas:
//   - Quién y para qué: si la shell avisó (PolkitRepository.expect), eso;
//     si no, lo que se sabe por la acción de polkit (montar un disco,
//     cambiar la red…), en español; y si no se conoce, el texto de polkit.
//   - Contraseña incorrecta: la ventana tiembla, se borra lo escrito y se
//     dice abajo. polkit abre otro intento solo.
//   - Mientras se revisa la contraseña no se puede escribir ni volver a
//     mandar.
//   - Escape o Cancelar cancelan la petición (el programa recibe "no").
//   - "Detalles" enseña lo que de verdad se va a hacer (la acción y el texto
//     original de polkit, con el comando de pkexec): la ventana es bonita,
//     pero no esconde qué estás autorizando.

pragma Singleton

import QtQuick
import Quickshell
import qs.data.session

Singleton {
    id: root

    readonly property var flow: PolkitRepository.flow
    readonly property bool active: PolkitRepository.active && root.flow !== null
    readonly property bool registered: PolkitRepository.registered

    readonly property string actionId: root.flow?.actionId ?? ""
    readonly property string polkitMessage: root.flow?.message ?? ""

    // Lo que avisó la shell para ESTA petición (se toma al empezar).
    property var expectation: null

    readonly property var known: root.describe(root.actionId)

    // "Ajustes del Sistema" / "" si no se sabe.
    readonly property string app: root.expectation?.app ?? root.known?.app ?? ""
    // "cambiar el idioma y la región del sistema"
    readonly property string reason: root.expectation?.reason ?? root.known?.reason ?? ""

    // El título grande.
    readonly property string title: {
        if (root.reason === "")
            return root.polkitMessage !== "" ? root.polkitMessage : "Se necesita tu contraseña.";
        if (root.app !== "")
            return root.app + " quiere " + root.reason + ".";
        return "Se necesita tu contraseña para " + root.reason + ".";
    }

    readonly property string userName: SessionRepository.userName
    readonly property string userPicture: SessionRepository.userPicture

    // Qué pide PAM ahora. La contraseña casi siempre; con lector de huella,
    // primero "Coloca tu dedo…" (sin campo de texto).
    readonly property bool needsResponse: root.flow?.isResponseRequired ?? false
    readonly property bool responseVisible: root.flow?.responseVisible ?? false
    readonly property string supplementary: root.flow?.supplementaryMessage ?? ""
    readonly property bool supplementaryIsError: root.flow?.supplementaryIsError ?? false

    // Lo mandaste y se está revisando.
    property bool checking: false
    // Cuántas veces falló en esta petición (para el texto y el temblor).
    property int failures: 0

    // Debajo del campo.
    readonly property string hint: {
        if (root.failures > 0 && !root.checking)
            return "Contraseña incorrecta. Inténtalo de nuevo.";
        if (root.supplementary !== "" && !/password|contraseña/i.test(root.supplementary))
            return root.supplementary;
        return "";
    }

    signal failed()

    function markFailed(): void {
        if (!root.checking)
            return;
        root.checking = false;
        root.failures += 1;
        root.failed();
    }

    function submit(text): void {
        if (!root.flow || !root.needsResponse || root.checking)
            return;
        root.checking = true;
        root.flow.submit(text);
    }

    function cancel(): void {
        if (root.flow)
            root.flow.cancelAuthenticationRequest();
    }

    // ── Para qué, por acción de polkit ───────────────────────
    // Las de la shell llegan con su aviso; esto es para lo demás (Nautilus,
    // NetworkManager, un pkexec en la terminal…).
    function describe(id): var {
        const rules = [
            [/^org\.freedesktop\.locale1\./, "Ajustes del Sistema", "cambiar el idioma y la región del sistema"],
            [/^org\.freedesktop\.timedate1\.set-time$/, "Ajustes del Sistema", "cambiar la fecha y la hora"],
            [/^org\.freedesktop\.timedate1\.set-timezone$/, "Ajustes del Sistema", "cambiar la zona horaria"],
            [/^org\.freedesktop\.timedate1\./, "Ajustes del Sistema", "cambiar cómo se ajusta la hora"],
            [/^org\.freedesktop\.hostname1\./, "", "cambiar el nombre del equipo"],
            [/^org\.freedesktop\.udisks2\.(filesystem-mount|encrypted-unlock)/, "Archivos", "abrir un disco"],
            [/^org\.freedesktop\.udisks2\.(eject|power-off)/, "Archivos", "expulsar un disco"],
            [/^org\.freedesktop\.udisks2\./, "Archivos", "modificar un disco"],
            [/^org\.freedesktop\.NetworkManager\./, "", "cambiar la configuración de red"],
            [/^org\.bluez\./, "", "cambiar la configuración de Bluetooth"],
            [/^org\.freedesktop\.login1\.(reboot|power-off|halt)/, "", "reiniciar o apagar el equipo"],
            [/^org\.freedesktop\.login1\.(suspend|hibernate)/, "", "suspender el equipo"],
            [/^org\.freedesktop\.systemd1\.manage-unit/, "", "iniciar o detener un servicio del sistema"],
            [/^org\.freedesktop\.packagekit\./, "", "instalar o actualizar software"],
            [/^org\.freedesktop\.fwupd\./, "", "actualizar el firmware del equipo"],
            [/^org\.freedesktop\.policykit\.exec$/, "", "ejecutar un programa como administrador"]
        ];
        const match = rules.find(rule => rule[0].test(id));
        return match ? { app: match[1], reason: match[2] } : null;
    }

    Connections {
        target: PolkitRepository

        // Empieza una petición: se toma el aviso de la shell (si hay) y se
        // limpia, para que no se use en la siguiente.
        function onFlowChanged() {
            root.checking = false;
            root.failures = 0;
            if (PolkitRepository.flow) {
                root.expectation = PolkitRepository.recentExpectation();
                PolkitRepository.forget();
            } else {
                root.expectation = null;
            }
        }
    }

    Connections {
        target: root.flow
        ignoreUnknownSignals: true

        function onAuthenticationFailed() {
            root.markFailed();
        }

        function onAuthenticationSucceeded() {
            root.checking = false;
        }

        // Si PAM vuelve a pedir algo (otro intento, un segundo factor), ya
        // no se está revisando.
        function onIsResponseRequiredChanged() {
            if (!root.flow?.isResponseRequired)
                return;
            if (root.flow.failed)
                root.markFailed();
            root.checking = false;
        }
    }
}
