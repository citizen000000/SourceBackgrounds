// "2D Clouds" by drift: https://www.shadertoy.com/view/4tdSWr
// CC BY-NC-SA 3.0 (Shadertoy default): https://creativecommons.org/licenses/by-nc-sa/3.0/
// Source HLSL adaptation, 2026: texture-backed simplex approximation; merged shape loops.
sampler CloudNoise : register(s0);
const float4 Clock : register(c0); // seconds, aspect, speed multiplier, time offset
const float4 Clouds : register(c1); // scale, cover, alpha, sky tint
struct PS_INPUT { float2 uv : TEXCOORD0; float4 color : TEXCOORD3; };

float noise(float2 p)
{
    // Generated signed half-float field: 64 world units, 512 texels, repeating.
    return tex2D(CloudNoise, p / 64.0 + 0.0009765625).r;
}

float2 warp(float2 p)
{
    // GLSL column-constructed mat2(1.6,1.2,-1.2,1.6) * p.
    return float2(1.6 * p.x - 1.2 * p.y, 1.2 * p.x + 1.6 * p.y);
}

float4 main(PS_INPUT input) : COLOR
{
    float2 p = float2(input.uv.x, 1.0 - input.uv.y);
    float2 baseUV = p * float2(Clock.y, 1.0);
    float time = (Clock.x * Clock.z + Clock.w) * 0.03;

    float q = 0.0;
    float amplitude = 0.1;
    float2 uv = baseUV * Clouds.x * 0.5;
    [unroll]
    for (int i = 0; i < 7; ++i)
    {
        q += noise(uv) * amplitude;
        uv = warp(uv);
        amplitude *= 0.4;
    }

    // Source ridge/shape loops have identical UVs: share each noise fetch.
    float r = 0.0;
    float f = 0.0;
    float ridgeWeight = 0.8;
    float shapeWeight = 0.7;
    uv = baseUV * Clouds.x - q + time;
    [unroll]
    for (int j = 0; j < 8; ++j)
    {
        float sampleNoise = noise(uv);
        r += abs(ridgeWeight * sampleNoise);
        f += shapeWeight * sampleNoise;
        uv = warp(uv) + time;
        ridgeWeight *= 0.7;
        shapeWeight *= 0.6;
    }
    f *= r + f;

    float c = 0.0;
    float weight = 0.4;
    uv = baseUV * Clouds.x * 2.0 - q + time * 2.0;
    [unroll]
    for (int k = 0; k < 7; ++k)
    {
        c += weight * noise(uv);
        uv = warp(uv) + time * 2.0;
        weight *= 0.6;
    }

    float c1 = 0.0;
    weight = 0.4;
    uv = baseUV * Clouds.x * 3.0 - q + time * 3.0;
    [unroll]
    for (int m = 0; m < 7; ++m)
    {
        c1 += abs(weight * noise(uv));
        uv = warp(uv) + time * 3.0;
        weight *= 0.6;
    }
    c += c1;

    float3 sky = lerp(float3(0.4, 0.7, 1.0), float3(0.2, 0.4, 0.6), p.y);
    float3 cloud = float3(1.1, 1.1, 0.9) * saturate(0.5 + 0.3 * c);
    f = Clouds.y + Clouds.z * f * r;
    float3 result = lerp(sky, saturate(Clouds.w * sky + cloud), saturate(f + c));
    return float4(saturate(result) * input.color.rgb, input.color.a);
}
