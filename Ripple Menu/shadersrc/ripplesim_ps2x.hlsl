// Source: wave simulation stored in the frame. Fullscreen GameLogo panel; draws only in the
// bottom-right state strip. Reads last frame (_rt_FullFrameFB1) and advances at 60 Hz.
#include "ripple_common.hlsl"
sampler Prev : register(s0);        // _rt_FullFrameFB1
const float4 Clock : register(c0);  // seconds
const float4 Menu : register(c2);   // x = 1 in menu, 0 with a local player
const float4 Ui : register(c3);     // button x, first y, y step, half height px
float2 TexBaseSize : register(c4);
struct PS_INPUT { float2 uv : TEXCOORD0; float4 color : TEXCOORD3; };

static const float3 HoverCode = float3(0.0, 0.627, 0.745);

float4 px(float2 pixel) { return tex2D(Prev, (pixel + 0.5) * TexBaseSize); }

// Returns hover (x) / press (y) for button k, plus its source mask at screen uv `suv`.
float3 source(float k, float2 suv, float2 res)
{
    float y = Ui.y + Ui.z * k;
    float3 c = px(floor(float2(Ui.x, y) * res) + 3.0).rgb;
    float3 e = abs(c - HoverCode);
    float2 centre = float2(Ui.x, y) + Ui.w * TexBaseSize * float2(7.6, 1.0);
    float2 d = (suv - centre) / float2(0.075, 0.014);
    return float3(step(e.x + e.y + e.z, 0.15), step(0.85, min(c.r, min(c.g, c.b))), exp(-dot(d, d)));
}

float4 main(PS_INPUT input) : COLOR
{
    float2 res = 1.0 / TexBaseSize;
    float4 L = rippleLayout(res);
    float2 p = floor(input.uv * res);
    float2 c = p - L.zw;
    float inRegion = step(0.0, c.x) * step(0.0, c.y);

    float t = Clock.x;
    float3 meta = px(L.zw).rgb;
    float valid = signatureOk(meta);
    float tick = tickOf(t);
    float doStep = valid * step(0.001, abs(tick - meta.r));

    // Wave step: neighbours clamped to the grid (columns L.z+1 .. L.z+W).
    float2 lo = L.zw + float2(1.0, 0.0);
    float2 hi = L.zw + L.xy;
    float4 s = px(p);
    float cur = dec(s.r);
    float prev = dec(s.g);
    float sum = dec(px(float2(max(p.x - 1.0, lo.x), p.y)).r) + dec(px(float2(min(p.x + 1.0, hi.x), p.y)).r)
              + dec(px(float2(p.x, max(p.y - 1.0, lo.y))).r) + dec(px(float2(p.x, min(p.y + 1.0, hi.y))).r);
    float h = (sum * 0.5 - prev) * 0.992;

    // Sources at this cell's screen position: buttons, then a raindrop every 0.6 s.
    float2 suv = (c - float2(1.0, 0.0) + 0.5) / L.xy;
    float3 b0 = source(0, suv, res), b1 = source(1, suv, res), b2 = source(2, suv, res);
    float3 b3 = source(3, suv, res), b4 = source(4, suv, res), b5 = source(5, suv, res);
    float hover = saturate(b0.x * b0.z + b1.x * b1.z + b2.x * b2.z + b3.x * b3.z + b4.x * b4.z + b5.x * b5.z);
    float press = saturate(b0.y * b0.z + b1.y * b1.z + b2.y * b2.z + b3.y * b3.z + b4.y * b4.z + b5.y * b5.z);
    h = lerp(h, 0.6 * sin(t * 14.0), hover);
    h = lerp(h, -1.0, press);
    float n = floor(t / 0.6);
    float2 drop = frac(sin(float2(n * 12.9898, n * 78.233)) * 43758.5453);
    float2 dd = (suv - drop) * float2(res.x / res.y, 1.0) * 40.0;
    h = min(h, lerp(h, -0.9, exp(-dot(dd, dd)) * step(frac(t / 0.6), 0.05)));
    h *= step(1.5 / 127.0, abs(h));

    float2 next = lerp(float2(s.r, s.g), float2(enc(h), enc(cur)), doStep);
    next = lerp(float2(enc(0.0), enc(0.0)), next, valid);
    float4 cell = float4(next, 0.0, 1.0);
    float4 metaOut = float4(tick, SigG, SigB, 1.0);
    float isMeta = step(c.x, 0.5);
    // Alpha 0 = not drawn: outside the strip, or connected (Menu.x = 0 via PlayerSpeed gate).
    return lerp(cell, metaOut, isMeta) * inRegion * step(0.5, Menu.x);
}
