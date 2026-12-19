// SHADER: el vidrio líquido de un cajón pegado al marco: el Centro de
// control (cuelga de arriba a la derecha), el portapapeles (sale de abajo,
// con `flip`), el menú de la app (cuelga de arriba a la IZQUIERDA, con
// `mirror`), Spotlight y la isla (al centro, con `both`: libres los dos
// lados) o el menú de Arch (sale del borde izquierdo, con `swapAxes`).
//
// Recibe una foto de lo que hay detrás (ya desenfocada un poco) del tamaño
// de toda la pantalla, y la dibuja dentro del cajón como la vería un vidrio:
//
//  0. Lupa. Todo el vidrio agranda un poco lo de atrás, como un vidrio
//     grueso.
//  1. Refracción. Cerca de la orilla libre (izquierda, esquina y la de
//     abajo; con flip, la de arriba) el
//     vidrio es como el canto de una lente: lo de atrás se dobla hacia
//     adentro. Es lo que hace que se vea "líquido" y no solo transparente.
//  2. Aberración. En ese mismo canto, el rojo y el azul se separan un poco,
//     como en un prisma.
//  3. Saturación. El vidrio aviva un poco los colores de atrás.
//  4. El negro. Pegado al marco (arriba; con flip, abajo) el cajón es el
//     negro del marco; hacia la orilla libre se va aclarando hasta dejar
//     ver el vidrio.
//
// Con flip todo se calcula como si el cajón colgara de arriba, con la
// altura al revés, y al final la dirección del doblez se voltea de vuelta.
// Con mirror, lo mismo de lado: como si estuviera pegado a la derecha, con
// el ancho al revés (la orilla libre queda a la derecha).
// Con both, los dos lados son libres: la mitad izquierda se calcula como un
// cajón con la orilla libre a la izquierda y la derecha, como su espejo.
// Con swapAxes, x e y se intercambian al principio y al final: el cajón está
// pegado a un borde de los LADOS y el negro va de ese borde hacia adentro.
//
// No dibuja ningún filo: la orilla se nota solo por cómo dobla lo de atrás.
//
// Compilar (qt6-shadertools):
//   /usr/lib/qt6/bin/qsb --qt6 --qsbversion 64 -o liquidglass.frag.qsb liquidglass.frag

#version 440

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 boxSize;       // tamaño del cajón, en px
    vec2 boxOrigin;     // esquina de arriba a la izquierda del cajón en la pantalla, en px
    vec2 screenSize;    // tamaño de la foto (la pantalla), en px
    float corner;       // radio de la esquina libre (abajo a la izquierda; con flip, arriba)
    float bevel;        // ancho del canto, en px
    float refraction;   // cuánto se dobla lo de atrás en el canto, en px
    float aberration;   // cuánto se separan los colores en el canto, en px
    float saturation;   // 1 = igual; más = colores más vivos
    float magnify;      // 1 = igual; más = lo de atrás se ve más grande
    float solidUntil;   // hasta qué fracción de la altura es negro
    float edgeAlpha;    // opacidad del negro en la orilla libre
    float flip;         // 0 = cuelga de arriba; 1 = sale de abajo
    float mirror;       // 0 = pegado a la derecha; 1 = pegado a la izquierda
    float both;         // 1 = libres los dos lados (dos esquinas redondas)
    float swapAxes;     // 1 = pegado a un lado (x e y intercambiados)
    float shade;        // oscurece todo el vidrio (0 = nada): el de Mission
                        // Control, que oscurece también lo de atrás
};

layout(binding = 1) uniform sampler2D source;

vec3 backdrop(vec2 px) {
    vec2 uv = clamp((boxOrigin + px) / screenSize, vec2(0.0), vec2(1.0));
    return texture(source, uv).rgb;
}

void main() {
    vec2 p = qt_TexCoord0 * boxSize;
    // Con swapAxes, todo lo de abajo trabaja en el cajón "acostado".
    vec2 size = mix(boxSize, boxSize.yx, swapAxes);
    vec2 sp = mix(p, p.yx, swapAxes);
    // Con both, cada mitad tiene su orilla libre: la izquierda como siempre
    // y la derecha espejada.
    float m = mix(mirror, step(size.x * 0.5, sp.x), both);
    // El mismo punto, como si el cajón colgara de arriba a la derecha.
    vec2 lp = vec2(mix(sp.x, size.x - sp.x, m), mix(sp.y, size.y - sp.y, flip));

    // Distancia a la orilla libre (d) y hacia dónde queda (n, hacia afuera).
    vec2 c = vec2(corner, size.y - corner);
    float d;
    vec2 n;
    if (lp.x < c.x && lp.y > c.y) {
        vec2 v = lp - c;
        float l = max(length(v), 0.0001);
        d = corner - l;
        n = v / l;
    } else if (lp.x < size.y - lp.y) {
        d = lp.x;
        n = vec2(-1.0, 0.0);
    } else {
        d = size.y - lp.y;
        n = vec2(0.0, 1.0);
    }
    // De vuelta a la pantalla: con flip, "abajo" era arriba; con mirror,
    // "izquierda" era derecha; con swapAxes, x era y.
    n.y = mix(n.y, -n.y, flip);
    n.x = mix(n.x, -n.x, m);
    n = mix(n, n.yx, swapAxes);

    // Fuera de la esquina redondeada: nada (con 1 px de suavizado).
    float inside = clamp(d + 0.5, 0.0, 1.0);

    // El canto: 1 en la orilla, 0 a `bevel` px hacia adentro. Curva
    // cuadrática: el doblez se concentra pegado a la orilla, como en una lente.
    float t = clamp(1.0 - d / bevel, 0.0, 1.0);
    float bend = t * t;

    // Lo de atrás se toma de más adentro: la orilla "jala" la imagen. Y
    // todo se acerca al centro del cajón: la lupa.
    vec2 q = p - n * refraction * bend;
    vec2 mid = boxSize * 0.5;
    q = mid + (q - mid) / magnify;
    vec2 ab = n * aberration * bend;
    vec3 col;
    col.r = backdrop(q + ab).r;
    col.g = backdrop(q).g;
    col.b = backdrop(q - ab).b;

    float gray = dot(col, vec3(0.299, 0.587, 0.114));
    col = clamp(mix(vec3(gray), col, saturation), 0.0, 1.0);

    // El negro, desde el marco hacia la orilla libre: entero hasta
    // solidUntil y de ahí baja en línea recta hasta edgeAlpha (como la
    // referencia de Apple; ver Theme.glass).
    float y = lp.y / size.y;
    float g = clamp((y - solidUntil) / max(1.0 - solidUntil, 0.001), 0.0, 1.0);
    float dark = mix(1.0, edgeAlpha, g);
    col *= 1.0 - dark;
    // La foto se tomó sin oscurecer: aquí se le pone lo mismo que al resto
    // de la pantalla, como si el negro de encima también la tapara.
    col *= 1.0 - shade;

    fragColor = vec4(col, 1.0) * inside * qt_Opacity;
}
