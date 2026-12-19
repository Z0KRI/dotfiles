// SHADER: el vidrio líquido de una pieza que FLOTA, sin marco pegado (las
// tarjetas y widgets del centro de notificaciones).
//
// Es el hermano de liquidglass.frag. Aquel es para un cajón pegado al marco:
// una sola orilla libre. Este es para un rectángulo redondeado suelto, así
// que las cuatro orillas y las cuatro esquinas son libres:
//
//  0. Lupa. Todo el vidrio agranda un poco lo de atrás.
//  1. Refracción. Cerca de cualquier orilla, lo de atrás se dobla hacia
//     adentro, como en el canto de una lente. La dirección sale de la
//     distancia al borde del rectángulo redondeado (su "SDF").
//  2. Aberración. En ese canto, el rojo y el azul se separan un poco.
//  3. Saturación. El vidrio aviva un poco los colores de atrás.
//  4. El negro. Encima va el negro del marco, más denso arriba que abajo
//     (darkTop → darkBottom): la tarjeta se lee aunque atrás haya blanco.
//
// No dibuja ningún filo: la orilla se nota solo por cómo dobla lo de atrás.
//
// Compilar (qt6-shadertools):
//   /usr/lib/qt6/bin/qsb --qt6 -o floatingglass.frag.qsb floatingglass.frag

#version 440

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 boxSize;       // tamaño de la pieza, en px
    vec2 boxOrigin;     // su esquina de arriba a la izquierda en la pantalla, en px
    vec2 screenSize;    // tamaño de la foto (la pantalla), en px
    float corner;       // radio de las cuatro esquinas
    float bevel;        // ancho del canto, en px
    float refraction;   // cuánto se dobla lo de atrás en el canto, en px
    float aberration;   // cuánto se separan los colores en el canto, en px
    float saturation;   // 1 = igual; más = colores más vivos
    float magnify;      // 1 = igual; más = lo de atrás se ve más grande
    float darkTop;      // opacidad del negro arriba
    float darkBottom;   // opacidad del negro abajo
};

layout(binding = 1) uniform sampler2D source;

vec3 backdrop(vec2 px) {
    vec2 uv = clamp((boxOrigin + px) / screenSize, vec2(0.0), vec2(1.0));
    return texture(source, uv).rgb;
}

void main() {
    vec2 p = qt_TexCoord0 * boxSize;
    vec2 half_ = boxSize * 0.5;
    vec2 rel = p - half_;

    // La distancia al borde del rectángulo redondeado (negativa adentro) y
    // hacia dónde queda la orilla más cercana (n, hacia afuera).
    float r = min(corner, min(half_.x, half_.y));
    vec2 q = abs(rel) - (half_ - vec2(r));
    float sd = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
    vec2 s = vec2(rel.x < 0.0 ? -1.0 : 1.0, rel.y < 0.0 ? -1.0 : 1.0);
    vec2 n;
    if (q.x > 0.0 && q.y > 0.0)
        n = normalize(q) * s;
    else if (q.x > q.y)
        n = vec2(s.x, 0.0);
    else
        n = vec2(0.0, s.y);

    float d = -sd;

    // Fuera de las esquinas: nada (con 1 px de suavizado).
    float inside = clamp(d + 0.5, 0.0, 1.0);

    // El canto: 1 en la orilla, 0 a `bevel` px hacia adentro. Curva
    // cuadrática: el doblez se concentra pegado a la orilla.
    float t = clamp(1.0 - d / max(bevel, 1.0), 0.0, 1.0);
    float bend = t * t;

    vec2 at = p - n * refraction * bend;
    at = half_ + (at - half_) / magnify;
    vec2 ab = n * aberration * bend;
    vec3 col;
    col.r = backdrop(at + ab).r;
    col.g = backdrop(at).g;
    col.b = backdrop(at - ab).b;

    float gray = dot(col, vec3(0.299, 0.587, 0.114));
    col = clamp(mix(vec3(gray), col, saturation), 0.0, 1.0);

    // El negro, más denso arriba.
    float dark = mix(darkTop, darkBottom, smoothstep(0.0, 1.0, p.y / boxSize.y));
    col *= 1.0 - dark;

    fragColor = vec4(col, 1.0) * inside * qt_Opacity;
}
