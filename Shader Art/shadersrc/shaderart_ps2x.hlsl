// "Shader Art Coding Introduction" by kishimisu.
// https://www.shadertoy.com/view/mtyGWy
// CC BY-NC-SA 3.0 (Shadertoy default): https://creativecommons.org/licenses/by-nc-sa/3.0/
// Tutorial: https://youtu.be/f4s1h2YETNY ; palette reference: https://iquilezles.org/articles/palettes/
// Source HLSL adaptation, 2026: native UV/time wiring and guarded division.
const float4 Clock : register(c0); // seconds, aspect, speed multiplier, time offset
struct PS_INPUT { float2 uv : TEXCOORD0; float4 color : TEXCOORD3; };

float3 palette(float t)
{
    return 0.5 + 0.5 * cos(6.28318 * (t + float3(0.263, 0.416, 0.557)));
}

float4 main(PS_INPUT input) : COLOR
{
    float time = Clock.x * Clock.z + Clock.w;
    float2 uv = float2((input.uv.x * 2.0 - 1.0) * Clock.y, 1.0 - input.uv.y * 2.0);
    float2 uv0 = uv;
    float radius = length(uv0);
    float3 result = 0.0;

    [unroll]
    for (int i = 0; i < 4; ++i)
    {
        uv = frac(uv * 1.5) - 0.5;
        float d = length(uv) * exp(-radius);
        float3 col = palette(radius + i * 0.4 + time * 0.4);
        d = abs(sin(d * 8.0 + time) / 8.0);
        // Original diverges at exact zero. Clamp only the singular bright cores.
        d = pow(0.01 / max(d, 0.0001), 1.2);
        result += col * d;
    }

    return float4(saturate(result) * input.color.rgb, input.color.a);
}
