// Shared layout for the ripple menu. State lives in a bottom-right strip of the frame:
// column 0 = meta (row 0: tick, signature), columns 1..W = wave grid at 1/CELL resolution.
static const float CELL = 8.0;
static const float SigG = 0.2;
static const float SigB = 0.8;

// Height <-> 8-bit channel with exact zero at 128/255.
float enc(float h) { return (128.0 + clamp(h, -1.0, 1.0) * 127.0) / 255.0; }
float dec(float v) { return (v * 255.0 - 128.0) / 127.0; }

float tickOf(float t) { return fmod(floor(t * 60.0), 256.0) / 255.0; }

// Meta pixel carries the signature (and, for this frame, the current tick).
float signatureOk(float3 meta) { return step(abs(meta.g - SigG) + abs(meta.b - SigB), 0.02); }

// res = frame size px. Returns grid size (xy) and meta pixel origin (zw), in pixels.
float4 rippleLayout(float2 res)
{
    float2 grid = floor(res / CELL);
    return float4(grid, res - grid - float2(1.0, 0.0));
}
