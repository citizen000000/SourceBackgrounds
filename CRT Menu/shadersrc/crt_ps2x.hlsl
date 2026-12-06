// Source original: interactive CRT menu. The end-of-frame pass reads the hover/press
// background colours of six GameLogo buttons and lights the screen around them.
sampler Frame : register(s0);       // _rt_FullFrameFB1
const float4 Clock : register(c0);  // seconds
const float4 Look : register(c1);   // curvature, scanline strength, mask strength, glow
const float4 Look2 : register(c2);  // fringe px, vignette, flicker, grain
const float4 Ui : register(c3);     // button x (fraction), first y, y step, half button height px
float2 TexBaseSize : register(c4);  // 1 / frame size
struct PS_INPUT { float2 uv : TEXCOORD0; };

static const float3 HoverCode = float3(0.0, 0.627, 0.745);   // 0 160 190
static const float3 Accent = float3(0.15, 0.85, 1.0);

float3 fetch(float2 uv)
{
    return tex2D(Frame, uv).rgb;
}

// x = hovered, y = pressed, for the button whose top-left is at fraction (Ui.x, y).
float2 sensor(float y)
{
    float3 c = fetch((floor(float2(Ui.x, y) / TexBaseSize) + 3.5) * TexBaseSize);
    float3 e = abs(c - HoverCode);
    return float2(step(e.x + e.y + e.z, 0.15), step(0.85, min(c.r, min(c.g, c.b))));
}

float4 main(PS_INPUT input) : COLOR
{
    float2 res = 1.0 / TexBaseSize;
    float aspect = res.x / res.y;
    float t = Clock.x;

    // Which button is active, and where its centre is.
    float2 s0 = sensor(Ui.y);
    float2 s1 = sensor(Ui.y + Ui.z);
    float2 s2 = sensor(Ui.y + Ui.z * 2.0);
    float2 s3 = sensor(Ui.y + Ui.z * 3.0);
    float2 s4 = sensor(Ui.y + Ui.z * 4.0);
    float2 s5 = sensor(Ui.y + Ui.z * 5.0);
    float4 a = float4(dot(s0, 1), dot(s1, 1), dot(s2, 1), dot(s3, 1));
    float2 b = float2(dot(s4, 1), dot(s5, 1));
    float any = saturate(dot(a, 1) + dot(b, 1));
    float pressed = saturate(s0.y + s1.y + s2.y + s3.y + s4.y + s5.y);
    float slot = dot(a, float4(0, 1, 2, 3)) + dot(b, float2(4, 5));
    float2 centre = float2(Ui.x, Ui.y + Ui.z * slot) + Ui.w * TexBaseSize * float2(7.6, 1.0);

    // Barrel curvature, with a small swell while pressed.
    float2 p = input.uv * 2.0 - 1.0;
    float2 pa = p * float2(aspect / 1.3333, 1.0);
    float k = Look.x + 0.03 * pressed;
    p *= (1.0 + k * dot(pa, pa)) / (1.0 + k * 1.6);
    float2 uv = p * 0.5 + 0.5;
    float2 edge = saturate((1.0 - abs(p)) * res * 0.166);

    float2 d = (uv - centre) * float2(aspect, 1.0);
    float r = length(d);
    float near = any * exp(-r * 3.0);

    // Fringing, stronger near the active button.
    float2 f = (p * Look2.x + d * 30.0 * near) * TexBaseSize;
    float3 col = float3(fetch(uv + f).r, fetch(uv).g, fetch(uv - f).b);

    // 4-tap glow on bright parts.
    float2 t1 = TexBaseSize * 4.0;
    float3 g = fetch(uv + t1) + fetch(uv - t1) + fetch(uv + float2(t1.x, -t1.y)) + fetch(uv - float2(t1.x, -t1.y));
    col += Look.w * saturate(g * 0.25 - 0.35) * 1.6;

    // Hover: accent halo, ripples and a row band. Press: flash.
    col += Accent * any * (0.35 * exp(-r * r * 30.0) + 0.10 * (0.5 + 0.5 * sin(r * 70.0 - t * 9.0)) * exp(-r * 5.0));
    col += Accent * any * 0.12 * exp(-abs(uv.y - centre.y) * 90.0);
    col += pressed * 0.12;

    // Scanlines, aperture grille, vignette, flicker, grain.
    float lum = dot(col, float3(0.3, 0.59, 0.11));
    col *= 1.0 - Look.y * (0.5 - 0.5 * cos(uv.y * res.y * 2.0943951)) * (1.0 - 0.5 * lum);
    float m = frac(input.uv.x * res.x / 3.0) * 3.0;
    float3 mask = float3(step(m, 1.0), step(1.0, m) * step(m, 2.0), step(2.0, m));
    col *= lerp(float3(1, 1, 1), 0.55 + mask * 0.9, Look.z);
    float2 v = p * float2(0.8, 0.9);
    col *= 1.0 - Look2.y * dot(v, v);
    col *= 1.0 - Look2.z * (0.5 + 0.5 * sin(t * 377.0));
    float n = frac(sin(dot(input.uv * res + t * 61.0, float2(12.9898, 78.233))) * 43758.5453);
    col += (n - 0.5) * Look2.w;

    return float4(saturate(col) * edge.x * edge.y, 1.0);
}
