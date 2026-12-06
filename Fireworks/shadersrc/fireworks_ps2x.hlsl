// Original Source fireworks experiment, 2026. No external shader code/assets copied.
// Six animated radial bursts; generated spatial bases replace per-pixel particle loops.
sampler GlowBasis : register(s1);
sampler BurstEvents : register(s2);
const float4 Clock : register(c0); // seconds, aspect, playback speed, time offset
const float4 Style : register(c1); // brightness, cycle seconds, burst size, twinkle rate
const float4 FarField : register(c2); // distant RGB basis coefficients, unused
struct PS_INPUT { float2 uv : TEXCOORD0; float4 color : TEXCOORD3; };

float3 Burst(float2 screen, float seconds, float index)
{
    float cycle = seconds / Style.y + index / 6.0;
    float age = frac(cycle);
    float eventU = (floor(cycle) * 6.0 + index + 0.5) / 256.0;
    float3 placement = tex2D(BurstEvents, float2(eventU, 0.25)).xyz;
    float3 tint = tex2D(BurstEvents, float2(eventU, 0.75)).rgb;
    float2 center = placement.xy * float2(Clock.y, 1.0);
    float expansion = max(age, 0.025) * Style.z;
    float2 local = (screen - center) / expansion;

    float3 basis = tex2D(GlowBasis, local / 1.4 + 0.5).rgb;
    // Keep faint long-range glow without repeating/clamping bright sparks at edges.
    float3 distant = FarField.xyz * rsqrt(max(dot(local, local), 0.05));
    float edge = smoothstep(0.52, 0.68, max(abs(local.x), abs(local.y)));
    basis = lerp(basis, distant, edge);
    float phase = age * Style.w + placement.z;
    float2 oscillation = sin(float2(phase, phase + 1.570796327));
    float glow = max(0.0, basis.x + dot(basis.yz, oscillation));

    float fade = smoothstep(0.0, 0.28, 1.0 - age);
    float flash = exp2(-age * 90.0);
    float strength = (0.00032 + flash * 0.00055) * fade / expansion;
    return glow * strength * tint;
}

float4 main(PS_INPUT input) : COLOR
{
    float2 screen = float2((input.uv.x - 0.5) * Clock.y, 0.5 - input.uv.y);
    float seconds = Clock.x * Clock.z + Clock.w;
    float3 result = 0.0;
    [unroll]
    for (int burst = 0; burst < 6; ++burst)
        result += Burst(screen, seconds, float(burst));
    return float4(saturate(result * Style.x) * input.color.rgb, input.color.a);
}
