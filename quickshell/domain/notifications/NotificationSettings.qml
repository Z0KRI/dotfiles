pragma Singleton

// Las REGLAS de qué se hace con una notificación que llega, según Ajustes.
// Hay tres destinos, y `decide()` devuelve uno:
//
//   "show"  sale en la isla (y, si es de las que se guardan, al historial)
//   "keep"  no sale en la isla, pero se queda en el historial
//   "drop"  ni sale ni se guarda: se expira
//
// En orden:
//   1. Si la app tiene las notificaciones apagadas → drop.
//   2. Una llamada suena, salvo con No molestar sin "permitir llamadas".
//      Las llamadas no se guardan (BlueFerry las cierra al colgar).
//   3. Con No molestar o con los avisos apagados → keep (o drop si es de
//      las que no se guardan, como las transitorias del escritorio).
//   4. Todo lo demás → show.
//
// La lista de apps sale de dos lugares:
//
//   - El catálogo (AppCatalogRepository): viaja con los dotfiles, así que es
//     el mismo en todas tus computadoras. Sus apps salen en Ajustes aunque
//     aquí nunca hayan notificado.
//   - Lo que esta computadora ha visto (preferences.json): cada app que
//     notifica por primera vez se apunta sola, como en macOS, con su nombre
//     ya tipado (el de NotificationTypes).
//
// Encendida o apagada es de cada computadora, no del catálogo. Las que solo
// esta computadora conoce (`pending`) pasan al catálogo con `share()`.

import QtQuick
import Quickshell
import qs.data.system
import qs.data.notifications

Singleton {
    id: root

    readonly property bool banners: PreferencesRepository.notificationBanners
    readonly property bool allowCalls: DoNotDisturb.allowCalls

    // [{ name, phone, allowed, shared }], en orden alfabético. `shared` = está
    // en el catálogo.
    readonly property var apps: {
        const local = PreferencesRepository.notificationApps ?? [];
        const catalog = AppCatalogRepository.apps;

        const shared = catalog.map(app => {
            const mine = local.find(entry => entry.name === app.name);
            return {
                name: app.name,
                phone: app.phone,
                allowed: mine ? mine.allowed !== false : true,
                shared: true
            };
        });

        const own = local
            .filter(entry => !catalog.some(app => app.name === entry.name))
            .map(entry => Object.assign({}, entry, { shared: false }));

        return shared.concat(own)
            .sort((a, b) => String(a.name).localeCompare(String(b.name)));
    }

    // Las que esta computadora conoce y el catálogo todavía no.
    readonly property var pending: root.apps.filter(app => !app.shared)

    // Las manda al catálogo. El archivo queda cambiado en tus dotfiles: falta
    // que lo subas (commit y push) para que llegue a las demás.
    function share(): void {
        AppCatalogRepository.save(root.apps.map(app => ({ name: app.name, phone: !!app.phone })));
    }

    function entryFor(name) {
        return root.apps.find(app => app.name === name) ?? null;
    }

    function isAllowed(name): bool {
        const entry = root.entryFor(name);
        return entry ? entry.allowed !== false : true;
    }

    function decide(typed): string {
        if (!typed || typed.kind === "none")
            return "drop";

        if (typed.appName && !root.isAllowed(typed.appName))
            return "drop";

        if (typed.kind === "call")
            return DoNotDisturb.active && !root.allowCalls ? "drop" : "show";

        if (DoNotDisturb.active || !root.banners)
            return typed.keep ? "keep" : "drop";

        return "show";
    }

    // Apunta la app la primera vez que notifica. Si ya estaba, no escribe
    // nada: así no se reescribe el archivo de preferencias con cada mensaje.
    function remember(name, phone): void {
        const saved = PreferencesRepository.notificationApps ?? [];

        // BlueFerry 0.8 empezó a poner el título junto a la app ("Phone ·
        // Suney"), y antes de saber leerlo se apuntó así cada conversación
        // como si fuera una app. Esas entradas se limpian aquí, de paso.
        const apps = saved.filter(app => !(app.phone && String(app.name).indexOf(" \u00b7 ") >= 0));
        // Las del catálogo ya salen en la lista: no hace falta apuntarlas.
        const known = !name || apps.some(app => app.name === name)
                      || AppCatalogRepository.apps.some(app => app.name === name);

        if (known && apps.length === saved.length)
            return;

        PreferencesRepository.notificationApps = known
            ? apps
            : apps.concat([{ name: name, phone: !!phone, allowed: true }]);
    }

    // Una app del catálogo puede no estar apuntada aquí todavía: se apunta
    // al cambiarla.
    function setAllowed(name, on): void {
        const saved = PreferencesRepository.notificationApps ?? [];

        if (saved.some(app => app.name === name)) {
            PreferencesRepository.notificationApps = saved
                .map(app => app.name === name ? Object.assign({}, app, { allowed: on }) : app);
            return;
        }

        const entry = root.entryFor(name);
        PreferencesRepository.notificationApps = saved
            .concat([{ name: name, phone: entry ? !!entry.phone : false, allowed: on }]);
    }

    // La quita de la lista. Si vuelve a notificar, se apunta de nuevo. Una
    // del catálogo no se va de la lista (para eso se borra de apps.json):
    // solo vuelve a quedar encendida.
    function forget(name): void {
        PreferencesRepository.notificationApps = (PreferencesRepository.notificationApps ?? [])
            .filter(app => app.name !== name);
    }

    function setBanners(on): void {
        PreferencesRepository.notificationBanners = on;
    }

    function setAllowCalls(on): void {
        DoNotDisturb.setAllowCalls(on);
    }
}
