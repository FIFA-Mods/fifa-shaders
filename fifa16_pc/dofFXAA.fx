// dofFXAA.fx
// build: tools/fxtool.py build (D3DCompiler_46) - output is byte-identical to the FIFA 16 .fxo

string MatrixOrder = "gl";

SamplerState Sampler_LinearWrap = sampler_state
{
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = Linear;
    AddressU = Wrap;
    AddressV = Wrap;
};

SamplerState Sampler_AnisoWrap = sampler_state
{
    MinFilter = Anisotropic;
    MagFilter = Linear;
    MipFilter = Linear;
    AddressU = Wrap;
    AddressV = Wrap;
    MaxAnisotropy = 2;
};

SamplerState Sampler_LinearBorder = sampler_state
{
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = Linear;
    AddressU = Border;
    AddressV = Border;
};

SamplerState Sampler_LinearClamp = sampler_state
{
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = Linear;
    AddressU = Clamp;
    AddressV = Clamp;
};

SamplerState Sampler_PointWrap = sampler_state
{
    MinFilter = Point;
    MagFilter = Point;
    MipFilter = Point;
    AddressU = Wrap;
    AddressV = Wrap;
};

SamplerState Sampler_PointClamp = sampler_state
{
    MinFilter = Point;
    MagFilter = Point;
    MipFilter = None;
    AddressU = Clamp;
    AddressV = Clamp;
};

float4 fxaaXenonConstDir;
float fxaaQualitySubpix = 1.0f;
float fxaaQualityEdgeThreshold = 0.0f;
float fxaaQualityEdgeThresholdMin = 0.0f;
float fxaaConsoleEdgeSharpness = 2.0f;
float fxaaConsoleEdgeThreshold = 0.0f;
float fxaaConsoleEdgeThresholdMin = 0.0f;

SamplerState mainSampler = sampler_state
{
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = Linear;
    AddressU = Clamp;
    AddressV = Clamp;
};

SamplerState pointSampler = sampler_state
{
    MinFilter = Point;
    MagFilter = Point;
    MipFilter = Point;
    AddressU = Clamp;
    AddressV = Clamp;
};

Texture2D mainTexture;
Texture2D<uint> minmax;

float deltaMin = 1.0f;

struct VS_INPUT
{
    float4 position : POSITION0;         // xy = position, zw = uv
};

struct VS_OUTPUT
{
    float4 position : SV_Position;
    float2 uv : TEXCOORD0;
};

VS_OUTPUT vs_main(VS_INPUT IN)
{
    VS_OUTPUT OUT;
    OUT.position = float4(IN.position.xy, 0.0f, 1.0f);
    OUT.uv = IN.position.zw;
    return OUT;
}

// green is used as brightness
float luma(float2 uv) { return mainTexture.SampleLevel(mainSampler, uv, 0.0f).y; }

// search for the ends of an edge in both directions
struct EDGE_SEARCH
{
    float posNx;            // x and y are separate, vectors give another code
    float posNy;
    float posPx;
    float posPy;
    float endN;             // difference of the brightness at the ends
    float endP;
    bool doneN;
    bool doneP;
    bool running;
};

void advance(inout EDGE_SEARCH search, float2 step, float limit, float size)
{
    search.doneN = abs(search.endN) >= limit;
    search.doneP = abs(search.endP) >= limit;
    [flatten] if (!search.doneN) search.posNx -= step.x * size;
    [flatten] if (!search.doneN) search.posNy -= step.y * size;
    search.running = !search.doneN || !search.doneP;
    [flatten] if (!search.doneP) search.posPx += step.x * size;
    [flatten] if (!search.doneP) search.posPy += step.y * size;
}

void search_step(inout EDGE_SEARCH search, float2 step, float average, float limit, float size)
{
    float n = luma(float2(search.posNx, search.posNy));
    float p = luma(float2(search.posPx, search.posPy));
    [flatten] if (!search.doneN) search.endN = n - average * 0.5f;
    [flatten] if (!search.doneP) search.endP = p - average * 0.5f;
    advance(search, step, limit, size);
}

// FXAA 3.11 (Lottes, NVIDIA) with search steps of 1, 1.5, 2, 2, 2 and 8 pixels
float4 smooth_edges(float2 uv)
{
    // brightness of the neighbours: N = up, S = down, W = left, E = right
    float4 colorM = mainTexture.SampleLevel(mainSampler, uv, 0.0f);
    float M = colorM.y;
    float4 lowerRight = mainTexture.GatherGreen(mainSampler, uv);
    float4 upperLeft = mainTexture.GatherGreen(mainSampler, uv, int2(-1, -1));
    float E = lowerRight.z;
    float S = lowerRight.x;
    float SE = lowerRight.y;
    float NW = upperLeft.w;
    float N = upperLeft.z;
    float W = upperLeft.x;

    // nothing to do without contrast
    float maxSM = max(S, M);
    float minSM = min(S, M);
    float maxESM = max(E, maxSM);
    float minESM = min(E, minSM);
    float maxWN = max(N, W);
    float minWN = min(N, W);
    float rangeMax = max(maxWN, maxESM);
    float rangeMin = min(minWN, minESM);
    float rangeLimit = rangeMax * fxaaQualityEdgeThreshold;
    float range = rangeMax - rangeMin;
    rangeLimit = max(fxaaQualityEdgeThresholdMin, rangeLimit);
    if (range < rangeLimit)
        return colorM;

    float2 size;
    mainTexture.GetDimensions(size.x, size.y);
    float2 texel = 1.0f / size;
    float NE = mainTexture.SampleLevel(mainSampler, uv, 0.0f, int2(1, -1)).y;
    float SW = mainTexture.SampleLevel(mainSampler, uv, 0.0f, int2(-1, 1)).y;

    // direction of the edge
    float NS = N + S;
    float WE = W + E;
    float invRange = 1.0f / range;
    float NSWE = NS + WE;
    float horz1 = -2.0f * M + NS;
    float vert1 = -2.0f * M + WE;
    float NESE = NE + SE;
    float NWNE = NW + NE;
    float horz2 = -2.0f * E + NESE;
    float vert2 = -2.0f * N + NWNE;
    float NWSW = NW + SW;
    float SWSE = SW + SE;
    float horz4 = abs(horz1) * 2.0f + abs(horz2);
    float vert4 = abs(vert1) * 2.0f + abs(vert2);
    float horz3 = -2.0f * W + NWSW;
    float vert3 = -2.0f * S + SWSE;
    float horz = abs(horz3) + horz4;
    float vert = abs(vert3) + vert4;
    float corners = NWSW + NESE;
    float offset = texel.x;
    bool horizontal = horz >= vert;
    float sum = NSWE * 2.0f + corners;
    if (!horizontal) N = W;
    if (!horizontal) S = E;
    if (horizontal) offset = texel.y;
    float contrast = sum * (1.0f / 12.0f) - M;

    // the side with the larger difference
    float gradientN = N - M;
    float gradientS = S - M;
    float average = N + M;
    float averageS = S + M;
    bool sideN = abs(gradientN) >= abs(gradientS);
    float gradient = max(abs(gradientN), abs(gradientS));
    if (sideN) offset = -offset;
    float subpixel = saturate(abs(contrast) * invRange);

    // start between the two rows
    float2 start = uv;
    float2 step;
    step.x = !horizontal ? 0.0f : texel.x;
    step.y = horizontal ? 0.0f : texel.y;
    if (!horizontal) start.x += offset * 0.5f;
    if (horizontal) start.y += offset * 0.5f;
    EDGE_SEARCH search;
    search.posNx = start.x - step.x;
    search.posNy = start.y - step.y;
    search.posPx = start.x + step.x;
    search.posPy = start.y + step.y;
    float smooth1 = -2.0f * subpixel + 3.0f;
    search.endN = luma(float2(search.posNx, search.posNy));
    float smooth2 = subpixel * subpixel;
    search.endP = luma(float2(search.posPx, search.posPy));
    if (!sideN) average = averageS;
    float limit = gradient * 0.25f;
    float middle = M - average * 0.5f;
    float smooth3 = smooth1 * smooth2;
    bool middleNegative = middle < 0.0f;
    search.endN -= average * 0.5f;
    search.endP -= average * 0.5f;
    advance(search, step, limit, 1.5f);
    [flatten] if (search.running)
    {
        search_step(search, step, average, limit, 2.0f);
        [flatten] if (search.running)
        {
            search_step(search, step, average, limit, 2.0f);
            [flatten] if (search.running)
            {
                search_step(search, step, average, limit, 2.0f);
                [flatten] if (search.running)
                {
                    search_step(search, step, average, limit, 8.0f);
                }
            }
        }
    }

    // the nearer end decides whether the pixel is on the wrong side
    float distN = uv.x - search.posNx;
    float distP = search.posPx - uv.x;
    if (!horizontal) distN = uv.y - search.posNy;
    if (!horizontal) distP = search.posPy - uv.y;
    bool goodN = (search.endN < 0.0f) != middleNegative;
    float edgeLength = distP + distN;
    bool goodP = (search.endP < 0.0f) != middleNegative;
    float invLength = 1.0f / edgeLength;
    bool nearN = distN < distP;
    float dist = min(distN, distP);
    bool good = nearN ? goodN : goodP;
    float smooth4 = smooth3 * smooth3;
    float edgeOffset = dist * -invLength + 0.5f;
    float subpixelOffset = smooth4 * fxaaQualitySubpix;
    float amount = max(good ? edgeOffset : 0.0f, subpixelOffset);
    if (!horizontal) uv.x += amount * offset;
    if (horizontal) uv.y += amount * offset;
    return float4(mainTexture.SampleLevel(mainSampler, uv, 0.0f).xyz, M);
}

float4 ps_main(VS_OUTPUT IN) : SV_Target
{
    // minmax: smallest and largest blur of a tile (see cs_dof.fx), only tiles with different values are smoothed
    float2 size;
    minmax.GetDimensions(size.x, size.y);
    int packed = minmax.Load(int3(IN.uv * size, 0)).x;
    uint low = (packed >> 4) & 15;
    uint high = packed & 15;
    [branch] if (abs((float)low - (float)high) <= deltaMin)
        return mainTexture.Sample(pointSampler, IN.uv);
    return smooth_edges(IN.uv);
}

technique fxaa
{
    pass P0
    {
        AlphaBlendEnable = false;
        ZEnable = false;
        ZWriteEnable = false;
        CullMode = None;
        VertexShader = compile vs_5_0 vs_main();
        PixelShader = compile ps_5_0 ps_main();
    }
}
