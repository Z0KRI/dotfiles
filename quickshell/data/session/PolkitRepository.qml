pragma Singleton

// REPOSITORIO: tu shell es el AGENTE DE POLKIT de la sesión: la que te pide
// la contraseña cuando algo necesita permisos de administrador (Ajustes,
// pkexec, Nautilus al montar un disco, NetworkManager…). Antes lo hacía
// mate-polkit con su ventana gris; ahora la ventana es de la shell
// (modules/polkit).
//
// Quickshell trae el agente hecho (Quickshell.Services.Polkit): habla con
// polkitd y con PAM. Aquí solo se crea, y se cuida una cosa: en una sesión
// solo puede haber UN agente. Si al arrancar ya hay otro (el mate-polkit que
// abrió Hyprland antes de actualizar tus dotfiles), se cierra ese y se
// vuelve a intentar una vez.
//
// Y un recado: polkit no dice QUIÉN pide la contraseña ni para qué (pkexec
// solo dice "ejecutar /bin/sh -c … como superusuario"). Por eso, antes de
// pedir algo, los repositorios de la shell avisan aquí con `expect`
// ("Ajustes del Sistema", "cambiar el idioma y la región del sistema"), y
// la ventana lo usa si la petición llega en los segundos siguientes.

import QtQuick
import Quickshell
import Quickshell.Services.Polkit

Singleton {
    id: root

    property var agent: null
    readonly property bool registered: root.agent?.isRegistered ?? false
    readonly property var flow: root.agent?.flow ?? null
    readonly property bool active: root.agent?.isActive ?? false

    // Lo que avisó la shell: { app, reason, at }.
    property var expected: null

    function expect(app, reason): void {
        root.expected = { app: app, reason: reason, at: Date.now() };
    }

    // El aviso, si es reciente (polkit tarda poco; 45 s de margen por si
    // pkexec espera a que se cierre otra petición).
    function recentExpectation(): var {
        if (!root.expected || Date.now() - root.expected.at > 45000)
            return null;
        return root.expected;
    }

    function forget(): void {
        root.expected = null;
    }

    // ── internos ─────────────────────────────────────────────────
    property bool retried: false

    function start(): void {
        if (root.agent)
            root.agent.destroy();
        root.agent = agentComponent.createObject(root);
        check.restart();
    }

    Component {
        id: agentComponent

        PolkitAgent {}
    }

    // ¿Se registró? Si no, había otro agente: se cierra y se reintenta.
    Timer {
        id: check

        interval: 2000
        onTriggered: {
            if (root.registered)
                return;
            if (root.retried) {
                console.warn("[polkit] la shell no pudo ser el agente de polkit: hay otro corriendo.");
                return;
            }
            root.retried = true;
            console.log("[polkit] hay otro agente de polkit: se cierra y la shell toma su lugar.");
            Quickshell.execDetached(["sh", "-c",
                "pkill -f polkit-mate-authentication-agent-1; pkill -f polkit-gnome-authentication-agent-1; "
                + "pkill -x hyprpolkitagent; pkill -x lxpolkit; pkill -f polkit-kde-authentication-agent-1; exit 0"]);
            retry.restart();
        }
    }

    Timer {
        id: retry

        interval: 1000
        onTriggered: root.start()
    }

    Component.onCompleted: root.start()
}
