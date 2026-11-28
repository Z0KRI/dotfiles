-- ~/.config/hypr/theme/config/float_rules.lua
--
-- Ventanas que siempre deben flotar, declaradas en un solo sitio.
--
-- POR QUÉ ESTE MÓDULO EXISTE
--
-- En Hyprland, los efectos `float`, `center`, `size` y `move` de una window
-- rule son ESTÁTICOS: se leen una sola vez, al mapear la ventana
-- (CWindowRuleApplicator::readStaticRules). Solo se vuelven a leer si cambia
-- la etiqueta (`tag`) o el tipo de contenido (`content`) — nunca por un
-- cambio de título.
--
-- Eso basta para el Picture-in-Picture, que nace ya con su título puesto.
-- Pero NO basta para una ventana emergente de inicio de sesión: esa se mapea
-- con el título vacío y lo recibe cuando termina de cargar la página, que es
-- bastante después. Para entonces la window rule ya se evaluó y falló.
--
-- Solución: una sola tabla de reglas, usada de dos maneras.
--   - `estatica = true`  -> además se genera una window rule normal, para que
--                           la ventana nazca flotando y no haya parpadeo.
--   - siempre            -> se revisa también en el evento `window.title`,
--                           que sí llega cuando el título aparece tarde.
--
-- Los títulos se escriben como texto literal, no como expresión regular, y
-- este módulo los traduce a cada formato. Así no hay dos sintaxis que
-- mantener sincronizadas.

local M = {}


--------------------------
---- TABLA DE REGLAS -----
--------------------------
--
-- titulos  : lista de textos; basta con que el título CONTENGA uno de ellos
-- excluir  : si el título contiene alguno de estos, la regla NO se aplica
-- tamano   : { ancho, alto } en píxeles
-- posicion : { x, y } en píxeles — no se puede combinar con centrar
-- centrar  : true para dejarla en el centro del monitor
-- fijar    : true para que siga visible al cambiar de workspace
-- estatica : true si el título ya existe al mapearse (evita el parpadeo)

local REGLAS = {
    {
        nombre   = "browser-pip",
        titulos  = { "Picture-in-Picture", "Imagen sobre imagen" },
        tamano   = { 640, 360 },
        posicion = { 20, 20 },
        fijar    = true,
        estatica = true,
    },

    -- Ventanas emergentes de inicio de sesión (Google y compañía).
    --
    -- POR QUÉ ESTA LISTA ES ASÍ DE LARGA
    --
    -- Google no pone un título fijo: usa el encabezado de cada paso del
    -- flujo. Una misma ventana fue pasando por
    --   "Hi Z0KRI"
    --   "Get a code to sign in This extra step helps make sure it's really
    --    you signing in"
    -- así que no existe un solo patrón que valga para todo el recorrido.
    --
    -- Tampoco hay forma de reconocerla por su estructura: la clase es la
    -- misma que la de la ventana principal, `xdg_tag` viene vacío, y el
    -- match `modal` de Hyprland solo mira ventanas de XWayland (CWindow::
    -- isModal comprueba m_xwaylandSurface), mientras que Zen es Wayland
    -- nativo. El título es la única señal disponible.
    --
    -- Lo que salva la situación: basta con acertar UNA vez. En cuanto la
    -- ventana flota, la guarda `w.floating` de más abajo hace que no se
    -- vuelva a tocar, así que sigue flotando el resto de los pasos aunque
    -- ninguno de los títulos siguientes coincida.
    --
    -- Si algún día ves un paso que se queda en mosaico, añade su título
    -- aquí: con que salga una vez en el flujo, ya vale.
    {
        nombre  = "login-popup",
        titulos = {
            -- inglés
            "Sign in with Google",
            "Sign in - Google Accounts",
            "Get a code to sign in",
            "Choose an account",
            "2-Step Verification",
            "Verify it's you",
            -- español
            "Iniciar sesión con Google",
            "Acceder con Google",
            "Cuentas de Google",
            "Elige una cuenta",
            "Verificación en dos pasos",
            "Obtén un código para iniciar sesión",
        },
        -- NO usar excluir = { "Zen Browser" } aquí: resultó estar mal.
        -- Mirando una captura real de hyprctl, TODAS las ventanas de Zen
        -- llevan ese texto al final del título, tanto la principal
        --   "... - YouTube — Zen Browser"
        -- como las emergentes
        --   "Hi Z0KRI — Zen Browser Private Browsing"
        -- así que esa exclusión bloqueaba la regla entera en vez de filtrar
        -- solo la ventana principal. El mecanismo `excluir` sigue disponible
        -- para otras reglas; lo que no sirve es ese texto como discriminante.
        tamano  = { 500, 650 },
        centrar = true,
        -- Sin `estatica`: el título llega tarde, una window rule no serviría.
    },
}


-----------------------------------
---- 1. WINDOW RULES ESTÁTICAS ----
-----------------------------------

-- El motor de regex de Hyprland es RE2 y usa FullMatch: el patrón tiene que
-- casar con el título ENTERO, no con un trozo. Por eso envolvemos en `.*`.
-- RE2 tampoco soporta lookahead, así que las exclusiones solo se pueden
-- aplicar en la parte de Lua, más abajo.
local function escaparRE2(s)
    return (s:gsub("[%^%$%.%|%?%*%+%(%)%[%]{}\\]", "\\%0"))
end

for _, r in ipairs(REGLAS) do
    if r.estatica then
        local alternativas = {}
        for _, t in ipairs(r.titulos) do
            alternativas[#alternativas + 1] = escaparRE2(t)
        end

        hl.window_rule({
            name  = r.nombre,
            -- Deliberadamente SIN `class`: el identificador del navegador
            -- cambia entre versiones y canales, y eso rompe la regla en
            -- silencio. El título es mucho más estable.
            match = { title = ".*(" .. table.concat(alternativas, "|") .. ").*" },

            float  = true,
            size   = r.tamano   and (r.tamano[1] .. " " .. r.tamano[2])     or nil,
            move   = r.posicion and (r.posicion[1] .. " " .. r.posicion[2]) or nil,
            center = r.centrar  or nil,
            pin    = r.fijar    or nil,
        })
    end
end


---------------------------------------
---- 2. RESPALDO POR EVENTO (Lua) -----
---------------------------------------

-- Aquí se comparan textos literales con find(..., 1, true): el tercer
-- argumento desactiva los patrones de Lua, así que no hay que escapar nada.
--
-- Se compara en minúsculas porque Google cambia las mayúsculas entre pasos
-- y entre idiomas. Las letras acentuadas no les afecta lower(), que solo
-- toca ASCII, pero como se aplica a los dos lados por igual, da lo mismo.
local function contiene(texto, lista)
    local t_min = texto:lower()
    for _, t in ipairs(lista) do
        if t_min:find(t:lower(), 1, true) then return true end
    end
    return false
end

local function reglaPara(titulo)
    for _, r in ipairs(REGLAS) do
        if contiene(titulo, r.titulos) then
            if r.excluir and contiene(titulo, r.excluir) then
                return nil
            end
            return r
        end
    end
    return nil
end

-- SOLO VENTANAS RECIÉN ABIERTAS
--
-- El título por sí solo no basta: una ventana que YA existe también cambia
-- de título cuando navegas, así que iniciar sesión con Google dentro de la
-- ventana de siempre la haría flotar. Eso no es lo que se quiere: solo debe
-- flotar la ventana NUEVA que abre el sitio (la que nace en about:blank).
--
-- Como Hyprland no expone si una ventana es emergente ni quién la abrió,
-- el criterio es temporal: una ventana es "candidata" durante unos segundos
-- desde que se abre, y solo entonces se le mira el título. Pasado ese rato
-- queda establecida y sus cambios de título ya no la hacen flotar nunca.
--
-- [stable_id] = true
local candidatas = {}

local SEGUNDOS_DE_GRACIA = 15

local function marcarNueva(w)
    if not w then return end

    local id = w.stable_id
    if not id then return end

    candidatas[id] = true

    hl.timer(function()
        candidatas[id] = nil
    end, { timeout = SEGUNDOS_DE_GRACIA * 1000, type = "oneshot" })
end

local function aplicar(w)
    if not w then return end

    -- La puerta de entrada: si la ventana no es nueva, no se toca.
    if not candidatas[w.stable_id] then return end

    local titulo = w.title
    if not titulo or titulo == "" then return end

    local r = reglaPara(titulo)
    if not r then return end

    -- Si la window rule estática ya hizo su trabajo, no repetimos nada.
    if w.floating then return end

    -- Ya la atendimos: fuera de la lista, para no volver a entrar aquí.
    candidatas[w.stable_id] = nil

    hl.dispatch(hl.dsp.window.float({ action = "set", window = w }))

    if r.tamano then
        hl.dispatch(hl.dsp.window.resize({
            x = r.tamano[1], y = r.tamano[2], relative = false, window = w,
        }))
    end

    if r.posicion then
        hl.dispatch(hl.dsp.window.move({
            x = r.posicion[1], y = r.posicion[2], relative = false, window = w,
        }))
    elseif r.centrar then
        -- El centrado va DESPUÉS del tamaño: centrar antes de redimensionar
        -- dejaría la ventana descuadrada.
        hl.dispatch(hl.dsp.window.center({ window = w }))
    end

    if r.fijar and not w.pinned then
        hl.dispatch(hl.dsp.window.pin({ action = "set", window = w }))
    end
end

-- El orden de estos dos importa: window.open primero marca la ventana como
-- candidata, y solo después se le mira el título.
hl.on("window.open", function(w)
    marcarNueva(w)
    aplicar(w)        -- por si ya nace con el título puesto, como el PiP
end)

-- window.title es el evento clave: es el único que llega cuando el título
-- aparece después de mapearse, que es lo que pasa con la emergente de
-- inicio de sesión (nace en about:blank y recibe el título al cargar).
hl.on("window.title", aplicar)

-- Expuesto por si quieres forzar un repaso desde otro módulo.
M.aplicar = aplicar


------------------------------
---- 3. ESCAPE MANUAL --------
------------------------------

-- La lista de títulos nunca va a ser perfecta: Google puede estrenar un paso
-- con un encabezado que no esté contemplado, y entonces esa emergente se
-- queda en el mosaico. Para eso está esto: flota y centra la ventana activa,
-- sea cual sea. Lo usa un bind desde keybindings.lua.
function M.flotarYCentrarActiva()
    local w = hl.get_active_window()
    if not w then return end

    if not w.floating then
        hl.dispatch(hl.dsp.window.float({ action = "set", window = w }))
    end

    hl.dispatch(hl.dsp.window.center({ window = w }))
end

return M
