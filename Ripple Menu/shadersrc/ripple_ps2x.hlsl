// Source: renders the ripple menu. Upscales the wave grid stored in the frame, refracts the
// frame through it and hides the state strip (stock background art fills that area).
// Pass-through unless the strip holds this frame's state (signature + current tick) in the menu.
#include "ripple_common.hlsl"
sampler Frame : register(s0);       // _rt_FullFrameFB1 (this frame, includes state strip)
sampler Art43 : register(s1);       // console/background01
sampler ArtWide : register(s2);     // console/background01_widescreen
const float4 Clock : register(c0);  // seconds
const float4 Look : register(c1);   // refraction (uv per unit slope), sheen, tint, unused
const float4 Menu : register(c2);   // x = 1 in menu, 0 with a local player
float2 TexBaseSize : register(c4);
struct PS_INPUT { float2 uv : TEXCOORD0; };

float height(float2 suv, float4 L)
{
    float2 g = clamp(suv * L.xy, 0.5, L.xy - 0.5);
    return dec(tex2D(Frame, (L.zw + float2(1.0, 0.0) + g) * TexBaseSize).r);
}

float4 main(PS_INPUT input) : COLOR
{
    float2 res = 1.0 / TexBaseSize;
    float4 L = rippleLayout(res);
    float2 uv = input.uv;
    float2 e = 1.0 / L.xy;

    float3 meta = tex2D(Frame, (L.zw + 0.5) * TexBaseSize).rgb;
    float active = signatureOk(meta) * step(abs(meta.r - tickOf(Clock.x)), 0.5 / 255.0) * step(0.5, Menu.x);

    float h = height(uv, L);
    float hx = height(uv + float2(e.x, 0.0), L) - height(uv - float2(e.x, 0.0), L);
    float hy = height(uv + float2(0.0, e.y), L) - height(uv - float2(0.0, e.y), L);
    h *= active;
    hx *= active;
    hy *= active;

    float2 suv = saturate(uv + float2(hx, hy) * Look.x);
    float hidden = step(L.z, suv.x * res.x) * step(L.w, suv.y * res.y) * active;
    float3 art = lerp(tex2D(Art43, suv).rgb, tex2D(ArtWide, suv).rgb, step(1.55, res.x / res.y));
    float3 col = lerp(tex2D(Frame, suv).rgb, art, hidden);

    float3 n = normalize(float3(-hx * 6.0, -hy * 6.0, 1.0));
    float sheen = pow(saturate(dot(n, normalize(float3(-0.45, -0.6, 0.66)))), 40.0);
    col += Look.y * sheen + Look.z * float3(0.1, 0.55, 0.65) * abs(h);
    return float4(saturate(col), 1.0);
}
