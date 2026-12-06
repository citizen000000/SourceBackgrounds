// "nebula - space", pazimor (2016), https://www.shadertoy.com/view/4d3SWM
// Cloud field derived from "Simplicity", JoshP (2013), /view/lslGWr.
// CC BY-NC-SA 3.0, Shadertoy default. Source HLSL adaptation, 2026.
const float4 Clock : register(c0); // seconds, aspect, playback speed, time offset
struct PS_INPUT { float2 uv : TEXCOORD0; float4 color : TEXCOORD3; };
#define VOLUME_STEPS 3

// GLSL row-vector *= mat2(c,s,-s,c), expressed explicitly.
float2 rotate(float2 p, float angle)
{
    float s = sin(angle), c = cos(angle);
    return float2(c * p.x + s * p.y, -s * p.x + c * p.y);
}

float field(float3 p, float strength, float3 offset)
{
    float accum = 0.0, previous = 0.0, weights = 0.0;
    [unroll] for (int i = 0; i < 5; ++i)
    {
        float magnitude = max(dot(p, p), 0.000001);
        p = abs(p) / magnitude + offset;
        float weight = exp(-float(i) / 7.0);
        accum += weight * exp(-strength * pow(abs(magnitude - previous), 2.3));
        weights += weight;
        previous = magnitude;
    }
    return max(0.0, 5.0 * accum / weights - 0.7);
}

float4 main(PS_INPUT input) : COLOR
{
    float time = Clock.x * Clock.z + Clock.w;
    float2 uv = float2(input.uv.x * 2.0 - 1.0, 1.0 - input.uv.y * 2.0);
    uv *= float2(Clock.y, 1.0) / max(Clock.y, 1.0);
    float angle = 0.9 + time * 0.04;
    float3 dir = float3(uv * 3.9, 1.0);
    float3 forward = float3(0, 0, 1);
    float3 origin = float3(-2.5 + 1.1 * cos(0.01 * time) + 0.001 * time,
                           -2.5 + 1.1 * sin(0.01 * time) + 0.001 * time,
                           0.003 * time);
    dir.xy = rotate(dir.xy, angle);
    dir.xz = rotate(dir.xz, 0.9);
    dir.yz = rotate(dir.yz, -0.6);
    forward.xy = rotate(forward.xy, angle);
    forward.xz = rotate(forward.xz, 0.9);
    forward.yz = rotate(forward.yz, -0.6);
    origin.xy = -rotate(origin.xy, angle);
    origin.xz = rotate(origin.xz, 0.9);
    origin.yz = rotate(origin.yz, -0.6);
    float travel = (time - 3311.0) * 0.005 * cos(time * 0.02 + 0.785398163);
    origin += forward * travel;
    float shift = frac(travel / 0.190);
    float zoffset = -shift * 0.190;
    float strength = 7.0 + 0.03 * log(0.000001 + frac(sin(time) * 4373.11));
    float3 offset = float3(-0.5, -0.8 + 0.1 * sin(time * 0.2 + 2.0),
                           -1.1 + 0.3 * cos(time * 0.15));
    float3 stars = 0.0, clouds = 0.0;
    [unroll] for (int r = 0; r < VOLUME_STEPS; ++r)
    {
        float distance = 0.24 + float(r) * 0.190;
        float3 p = origin + (distance + zoffset) * dir;
        float3 q = (origin + (distance + 0.095 + zoffset) * dir) * (1.9 / 3.9);
        // GLSL mod is floor-based, including for negative coordinates.
        p = abs(0.45 - frac(p / 0.9) * 0.9);
        q = abs(0.45 - frac(q / 0.9) * 0.9);
        float density = field(q, strength, offset);
        float previous = 0.0, a = 0.0;
        [unroll] for (int i = 0; i < 4; ++i)
        {
            p = abs(p) / max(dot(p, p), 0.000001) - 0.89;
            float radius = length(p);
            if (i > 2) a += abs(radius - previous);
            previous = radius;
        }
        a = a * a * a;
        float s = distance + zoffset;
        float fade = pow(0.56, max(0.0, float(r) - shift));
        stars += fade;
        if (r == 0) fade *= 1.0 - shift;
        if (r == VOLUME_STEPS - 1) fade *= shift;
        stars += float3(s, s * s, s * s * s * s) * a * 0.2 * fade;
        clouds += float3(0.2 * density * density * density,
                         0.4 * density * density, 0.7 * density) * fade;
    }
    stars = lerp(length(stars), stars, 0.4);
    float3 result = stars * 0.01 + clouds * 0.2;
    return float4(saturate(result) * input.color.rgb, input.color.a);
}
