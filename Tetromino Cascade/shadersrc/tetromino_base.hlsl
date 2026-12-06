// Source original. Visual inspiration: "Tetris!" by Kali (Shadertoy XllGDj).
const float4 Clock : register(c0); // seconds, aspect, speed, offset
struct PS_INPUT { float2 uv : TEXCOORD0; float4 color : TEXCOORD3; };
#ifdef DENSE_GRID
static const float IndexBias = 0.5;
#else
static const float IndexBias = 0.0;
#endif

float modN(float n, float divisor)
{
    // Integer inputs; bias the quotient away from rounding at exact multiples.
    return n - divisor * floor((n + 0.25) / divisor);
}

float select4(float4 v, float i)
{
    return lerp(lerp(v.x, v.y, step(1.0 - IndexBias, i)), lerp(v.z, v.w, step(3.0 - IndexBias, i)), step(2.0 - IndexBias, i));
}

float layout(float2 bay, float round)
{
    return modN(bay.x + 2.0 * bay.y + round, 4.0);
}

#ifdef VARIED_WIDE_GRID
float2 wideLayout(float2 bay, float round, float wide)
{
    // Eight independently tiled layouts, not four layouts plus their mirrors.
    // Apply to both normal and widescreen materials.
    float phase = bay.y + round;
    float stride = 1.0 + 2.0 * modN(phase, 4.0);
    float index = modN(bay.x * stride + 2.0 * bay.y + phase, 8.0);
    return float2(index, modN(floor(round * 0.5) + bay.y, 2.0));
}
#endif

// Each 4x4 bay has four tetrominoes; a cell's two bits say which lands there.
// Rows are packed left-to-right (low bits first), from floor to ceiling.
float tileRank(float2 localCell, float pattern, float flip)
{
#ifdef VARIED_WIDE_GRID
    float bank = step(3.5, pattern);
    float choice = modN(pattern, 4.0);
    // Two row bytes packed per literal to stay within 32 constant registers.
    float4 rows = lerp(lerp(float4(33216,34276,34789,49129), float4(64,54859,54891,64111), step(0.5, choice)),
                       lerp(float4(21509,42025,44073,64767), float4(36864,38037,46253,49087), step(2.5, choice)),
                       step(1.5, choice));
#else
    float4 rows = lerp(lerp(float4(192,228,229,233), float4(64,75,107,111), step(1.0 - IndexBias, pattern)),
                       lerp(float4(5,41,41,255), float4(0,149,173,191), step(3.0 - IndexBias, pattern)),
                       step(2.0 - IndexBias, pattern));
#endif
    float x = lerp(localCell.x, 3.0 - localCell.x, flip);
    float row = select4(rows, localCell.y);
#ifdef VARIED_WIDE_GRID
    float upper = floor((row + 0.5) / 256.0);
    row = lerp(row - upper * 256.0, upper, bank);
#endif
#ifdef DENSE_GRID
    // Sample the centre of the packed cell's interval. Extract a base-4 digit
    // without wrapping frac() at the exact zero-rank threshold.
    float prefix = floor((row + 0.5) * select4(float4(1.0,0.25,0.0625,0.015625), x));
    return modN(prefix, 4.0);
#else
    return floor(4.0 * frac(row * select4(float4(0.25,0.0625,0.015625,0.00390625), x)));
#endif
}

float3 tileColor(float pattern, float rank, float flip)
{
#ifdef VARIED_WIDE_GRID
    // Hue in twelfths, four nibbles per layout: I=6 O=2 T=9 S=4 Z=0 J=8 L=1.
    float packed = select4(lerp(float4(24904,32865,25112,39302), float4(5640,6182,4742,34369),
                                step(3.5, pattern)), modN(pattern, 4.0));
    float prefix = floor((packed + 0.5) * select4(float4(1.0,0.0625,0.00390625,0.000244140625), rank));
    float hue = modN(prefix, 16.0);
    // Mirroring changes chirality: J <-> L, S <-> Z. I/O/T are unchanged.
    float swapJL = 1.0 - step(0.5, min(abs(hue - 8.0), abs(hue - 1.0)));
    float swapSZ = 1.0 - step(0.5, min(abs(hue - 4.0), abs(hue)));
    hue = lerp(hue, 9.0 - hue, flip * swapJL);
    hue = lerp(hue, 4.0 - hue, flip * swapSZ);
    float h = hue / 12.0;
#else
    // JSLI / LIZJ / JLOI / IJTT. Tint the two neighbouring T pieces differently.
    float4 hues = lerp(lerp(float4(.61,.34,.075,.49), float4(.075,.49,.975,.61), step(1.0 - IndexBias, pattern)),
                       lerp(float4(.61,.075,.145,.49), float4(.49,.61,.75,.86), step(3.0 - IndexBias, pattern)),
                       step(2.0 - IndexBias, pattern));
    float h = select4(hues, rank);
#endif
    return 0.13 + 0.87 * saturate(abs(6.0 * frac(h + float3(0.0, 0.666667, 0.333333)) - 3.0) - 1.0);
}

float inside(float2 p, float2 size)
{
    float2 mask = step(0.0, p) * (1.0 - step(size, p));
    return mask.x * mask.y;
}

float tileMask(float2 f)
{
    float2 border = min(f, 1.0 - f);
    return smoothstep(0.019, 0.038, min(border.x, border.y));
}

float3 bevel(float2 f, float3 tint, float pulse)
{
    float2 lip = abs(f - 0.5);
#ifdef CONTINUOUS_DROPS
    float rim = smoothstep(0.3125, 0.5, max(lip.x, lip.y));
    float lightSide = saturate(0.5 + 0.75 * (f.y - f.x));
    return tint * (lerp(0.375 + 0.25 * f.y, 0.25 + 0.75 * lightSide, rim) + 0.25 * pulse);
#else
    float rim = smoothstep(0.33, 0.47, max(lip.x, lip.y));
    float lightSide = saturate(0.50 + 0.76 * (f.y - f.x));
    float face = 0.38 + 0.21 * f.y;
    float facet = 0.19 + 0.77 * lightSide;
    float shine = exp2(-24.0 * (f.y - 0.86) * (f.y - 0.86));
    return tint * (lerp(face, facet, rim) + 0.24 * pulse) + 0.073 * rim * lightSide * shine;
#endif
}

float4 main(PS_INPUT input) : COLOR
{
#ifdef VARIED_WIDE_GRID
    const float tiers = 4.0;
    float wide = step(1.5, Clock.y);
    float cols = 5.0 + wide + step(1.75, Clock.y);
#elif defined(CONTINUOUS_DROPS)
    const float tiers = 4.0;
    float cols = 5.0 + 2.0 * step(1.55, Clock.y);
#elif defined(DENSE_GRID)
    const float tiers = 3.0;
    float cols = 4.0 + step(1.55, Clock.y);
#else
    const float tiers = 2.0;
    float cols = 3.0 + step(1.55, Clock.y);
#endif
    float t = max(0.0, Clock.x * Clock.z + Clock.w);
#ifdef CONTINUOUS_DROPS
    float total = cols * (4.0 * tiers);
    float beat = 2.3 * t;
#elif defined(SHUFFLE_DROPS)
    const float maxDelay = 6.0;
    float total = cols * (4.0 * tiers + maxDelay);
    float beat = 2.3 * t;
#else
    float total = cols * (4.0 * tiers);
    float beat = 1.65 * t; // pieces per second
#endif
    float round = floor(beat / (total + 3.5));
    float seq = beat - round * (total + 3.5);
    float active = floor(seq);
    float sub = frac(seq);

    float2 boardSize = float2(4.0 * cols, 4.0 * tiers);
    float2 p = float2(input.uv.x, 1.0 - input.uv.y);
    float2 grid = (p - 0.5) * (1.036 * boardSize) + 0.5 * boardSize;
    float2 cell = clamp(floor(grid), 0.0, boardSize - 1.0);
#ifdef DENSE_GRID
    float2 bay = floor((cell + 0.25) * 0.25);
#else
    float2 bay = floor(cell * 0.25);
#endif
#ifdef VARIED_WIDE_GRID
    float2 tileLayout = wideLayout(bay, round, wide);
    float pattern = tileLayout.x;
    float flip = tileLayout.y;
#else
    float pattern = layout(bay, round);
    float flip = modN(floor(round * 0.5) + bay.x + bay.y, 2.0);
#endif
    float rank = tileRank(cell - 4.0 * bay, pattern, flip);
#ifdef CONTINUOUS_DROPS
    // Three lane groups. Run only the groups that have pieces in each phase:
    // A+B for 3 laps, A for 3, everyone for 10, B+C for 3, C for 3.
    // This gives each lane 16 drops, with no idle slots or shared row milestones.
    float b = floor(cols / 3.0);
    float4 lengths = float4(3.0 * (2.0 + b), 6.0, 10.0 * cols, 3.0 * (cols - 2.0));
    float4 ends = float4(lengths.x, lengths.x + lengths.y,
                         lengths.x + lengths.y + lengths.z, total - 3.0 * (cols - 2.0 - b));
    float done = step(total - 0.5, active);
    float pick = min(active, total - 1.0);
    float4 phase = step(ends - 0.5, pick);
    float first = 2.0 * phase.z + b * phase.w;
    float span = 2.0 + b + dot(phase, float4(-b, cols - 2.0, -2.0, -b));
    float tick = pick - dot(phase, lengths);
    float lap = floor((tick + 0.25) / span);
    float entry = tick - lap * span;

    // Permute lanes per round; rotate the eligible lanes each lap.
#ifdef VARIED_WIDE_GRID
    float parity = modN(round, 2.0);
    // Reversing the lane order also works for the six-bay widescreen preset.
    float wideLane = lerp(bay.x, cols - 1.0 - bay.x, parity);
    float lane = modN(lerp((2.0 + parity) * bay.x, wideLane, wide) + round, cols);
#else
    float lane = modN((2.0 + modN(round, 2.0)) * bay.x + round, cols);
#endif
    float laneOffset = lane - first;
    float eligible = step(-0.5, laneOffset) * (1.0 - step(span - 0.5, laneOffset));
    float slot = modN(laneOffset + lap + round, span);
    float early = 1.0 - step(1.5, lane);
    float middle = (1.0 - early) * (1.0 - step(1.5 + b, lane));
    float localPiece = 3.0 * (phase.x * (early + middle) + phase.y * early + phase.w * (1.0 - early))
                     + 10.0 * phase.z + eligible * lap;
    float lockedCount = lerp(localPiece + eligible * step(0.5, entry - slot), 4.0 * tiers, done);
    float localId = 4.0 * bay.y + rank;
    float locked = step(0.5, lockedCount - localId);
    float selected = eligible * (1.0 - done) * (1.0 - step(0.5, abs(entry - slot)));
#elif defined(SHUFFLE_DROPS)
    float sweep = floor((active + 0.25) / cols);
    float entry = active - sweep * cols;
    // Give the columns different start times, then shuffle the order every sweep.
    // Multipliers 1 and 3 are both coprime to both supported column counts.
    float lane = lerp(bay.x, cols - 1.0 - bay.x, modN(round, 2.0));
    float delayRank = modN(3.0 * lane + round, cols);
    float delay = floor((maxDelay * delayRank + 0.25) / (cols - 1.0));
    float key = frac((sweep + 19.0 * modN(round, 31.0)) * 0.61803399);
    float stride = 1.0 + 2.0 * step(0.5, key);
    float slot = modN(stride * bay.x + floor(key * 127.0), cols);
    float localPiece = sweep - delay;
    float lockedCount = localPiece + step(0.5, entry - slot);
    float localId = 4.0 * bay.y + rank;
    float locked = step(0.5, lockedCount - localId);
    float thump = locked * (1.0 - step(0.5, abs(entry - slot - 1.0)))
                * (1.0 - step(0.5, abs(localPiece - localId))) * saturate(1.0 - 3.0 * sub);
#else
    // Interleave placements across a tier instead of finishing one bay at a time.
    float slot = modN(round + rank + bay.y + cols - bay.x, cols);
    float id = (4.0 * bay.y + rank) * cols + slot;
#ifdef DENSE_GRID
    float locked = step(0.5, active - id);
    float thump = (1.0 - step(0.5, abs(active - id - 1.0))) * saturate(1.0 - 3.0 * sub);
#else
    float locked = step(id + 1.0, active);
    float thump = step(active, id + 1.0) * saturate(1.0 - 3.0 * sub);
#endif
#endif

    // Top-down wipe: rest full first, sweep the board off, then rest empty.
    float clearY = (1.0 - saturate((seq - total - 0.85) / 1.75)) * (boardSize.y + 1.0) - 0.5;
    float wipe = smoothstep(-0.14, 0.14, clearY - grid.y);
    float edge = saturate(1.0 - 3.0 * abs(clearY - grid.y));

    float2 f = frac(grid);
#ifdef CONTINUOUS_DROPS
    float2 cellBorder = min(f, 1.0 - f);
    float gridLine = saturate(1.0 - 64.0 * min(cellBorder.x, cellBorder.y));
    float3 col = float3(0.015625, 0.015625, 0.03125) + (p.y + gridLine) * 0.015625;
#else
    float gridLine = 1.0 - smoothstep(0.008, 0.025, min(min(f.x, 1.0 - f.x), min(f.y, 1.0 - f.y)));
    float3 col = float3(0.016,0.020,0.038) + (0.018 * p.y + 0.014 * gridLine);
    float3 fixedCol = bevel(f, tileColor(pattern, rank, flip), thump);
    col = lerp(col, fixedCol, locked * inside(grid, boardSize) * wipe * tileMask(f));
#endif

#if defined(SHUFFLE_DROPS) || defined(CONTINUOUS_DROPS)
    float wave = clamp(localPiece, 0.0, 4.0 * tiers - 1.0);
    float tier = floor((wave + 0.25) * 0.25);
    float kind = wave - 4.0 * tier;
    float column = bay.x;
#else
    float wave = floor((active + 0.01) / cols);
    float tier = floor(wave * 0.25);
    float kind = wave - 4.0 * tier;
    float entry = active - wave * cols;
    float column = modN(round + kind + tier + cols - entry, cols);
#endif
    float2 targetBay = float2(column, tier);
    float drop = saturate(sub / 0.84);
    float shift = max(0.0, boardSize.y + 0.12 - 4.0 * tier) * (1.0 - drop * drop);
    float2 q = grid - 4.0 * targetBay - float2(0.0, shift);
#ifdef VARIED_WIDE_GRID
    float2 movingLayout = wideLayout(targetBay, round, wide);
    float movingPattern = movingLayout.x;
    float movingFlip = movingLayout.y;
#else
    float movingPattern = layout(targetBay, round);
    float movingFlip = modN(floor(round * 0.5) + column + tier, 2.0);
#endif
    float movingRank = tileRank(clamp(floor(q), 0.0, 3.0), movingPattern, movingFlip);
#ifdef CONTINUOUS_DROPS
    float moving = selected * inside(q, float2(4.0,4.0)) * (1.0 - step(0.5, abs(movingRank - kind)));
#elif defined(SHUFFLE_DROPS)
    float moving = step(-0.5, localPiece) * step(0.5, 4.0 * tiers - localPiece)
                 * (1.0 - step(0.5, abs(entry - slot))) * inside(q, float2(4.0,4.0))
                 * (1.0 - step(0.5, abs(movingRank - kind)));
#elif defined(DENSE_GRID)
    float moving = step(0.5, total - active) * inside(q, float2(4.0,4.0))
                 * (1.0 - step(0.5, abs(movingRank - kind)));
#else
    float moving = step(active + 1.0, total) * inside(q, float2(4.0,4.0))
                 * (1.0 - abs(sign(movingRank - kind)));
#endif
#ifdef CONTINUOUS_DROPS
    // Choose the cell first, then shade once; both cell styles share a bevel.
    float2 tileUV = lerp(f, frac(q), moving);
    float huePattern = lerp(pattern, movingPattern, moving);
    float hueRank = lerp(rank, kind, moving);
    float mask = lerp(locked * inside(grid, boardSize) * wipe, 1.0, moving);
    float hueFlip = lerp(flip, movingFlip, moving);
    float3 lit = bevel(tileUV, tileColor(huePattern, hueRank, hueFlip), moving * step(0.84, sub));
    col = lerp(col, lit, mask * tileMask(tileUV));
#else
    float3 fallingCol = bevel(frac(q), tileColor(movingPattern, kind, movingFlip), 0.12 + 0.72 * smoothstep(0.81, 0.84, sub));
    col = lerp(col, fallingCol, moving * tileMask(frac(q)));
#endif

    col += float3(0.20, 0.38, 0.52) * edge * step(total + 0.85, seq);
    // Gentle shading at the lower left keeps the stock menu legible.
    col *= 1.0 - 0.36 * (1.0 - p.x) * (1.0 - p.y);
    return float4(saturate(col) * input.color.rgb, input.color.a);
}
