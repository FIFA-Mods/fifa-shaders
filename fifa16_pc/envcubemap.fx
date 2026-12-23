// envcubemap.fx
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

float4x4 WorldViewProj;
float scale = 1.0f;
float rougness = 0.0f;
int side = 0;

TextureCube skyTexture;

SamplerState skySampler = sampler_state
{
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = Linear;
    AddressU = Clamp;
    AddressV = Clamp;
};

Texture2D samplesTexture;
Texture2D probTex;
Texture2D probEnvTex;
Texture2D marginalProbTex;
Texture2D unwrapTex;
Texture2DArray dualparaboloidTex;

cbuffer SampleBuffer
{
    float4 samples[512];
};

SamplerState LinearSampler = sampler_state
{
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = Linear;
    AddressU = Clamp;
    AddressV = Clamp;
};

float intensity;
float3 BottomLeft;
float3 TopRight;
int numSamples = 256;
int samplingMethod = 0;

RWTexture2DArray<float3> dualparaboloidUAV;
RWTexture2DArray<float> lumUAV;
Texture2DArray dualparaboloid;

float4x4 ViewProjection;
float4 center;
int sampleLevel = 0;

static const float PI = 3.14159265f;

struct VS_INPUT
{
    float3 position : POSITION0;
};

struct VS_INPUT_SCREEN
{
    float4 position : POSITION0;
};

struct VS_INPUT_COLOR
{
    float3 position : POSITION0;
    float4 color : COLOR0;
};

struct VS_OUTPUT
{
    float3 direction : TEXCOORD0;
    float4 position : SV_POSITION;
    float3 color : COLOR0;
};

struct VS_OUTPUT_SPHERE
{
    float4 color : COLOR0;
    float3 normal : NORMAL0;
    float4 position : SV_POSITION;
};

VS_OUTPUT vs_main(VS_INPUT IN)
{
    VS_OUTPUT OUT;
    OUT.direction = IN.position;
    OUT.position = mul(float4(IN.position * scale, 1.0f), WorldViewProj);
    OUT.color = 0.0f;
    return OUT;
}

float4 ps_main(VS_OUTPUT IN) : SV_Target
{
    return skyTexture.Sample(skySampler, IN.direction) * intensity;
}

// one side of the cube: 0 = +x, 1 = -x, 2 = +y, 3 = -y, 4 = +z, 5 = -z
VS_OUTPUT vs_side(VS_INPUT_SCREEN IN)
{
    VS_OUTPUT OUT;
    float3 dir = float3(IN.position.xy, side % 2 ? -1.0f : 1.0f);
    float3 color = 0.0f;
    if (side == 0)
    {
        dir = float3(dir.z, dir.y, -dir.x);
        color = float3(1.0f, 0.0f, 0.0f);
    }
    if (side == 1)
    {
        dir = dir.zyx;
        color = float3(1.0f, 0.0f, 0.0f);
    }
    if (side == 2)
    {
        dir = float3(dir.x, dir.z, -dir.y);
        color = float3(0.0f, 1.0f, 0.0f);
    }
    if (side == 3)
    {
        dir = dir.xzy;
        color = float3(0.0f, 1.0f, 0.0f);
    }
    if (side == 4)
        color = float3(0.0f, 0.0f, 1.0f);
    if (side == 5)
    {
        dir.x = -dir.x;
        color = float3(0.0f, 0.0f, 1.0f);
    }
    OUT.direction = dir;
    OUT.color = color;
    OUT.position = float4(IN.position.xy, 0.0f, 1.0f);
    return OUT;
}

// microfacet distribution (GGX) without 1 / PI
float ggx(float NdotH, float a2)
{
    float d = NdotH * NdotH * (a2 - 1.0f) + 1.0f;
    return a2 / (d * d);
}

// Hammersley sequence, as in the Unreal Engine 4 (Karis, "Real Shading in Unreal Engine 4")
uint reverse_bits(uint bits)
{
    bits = (bits << 16) | (bits >> 16);
    bits = ((bits & 0x55555555) << 1) + ((bits & 0xaaaaaaaa) >> 1);
    bits = ((bits & 0x33333333) << 2) + ((bits & 0xcccccccc) >> 2);
    bits = ((bits & 0x0f0f0f0f) << 4) + ((bits & 0xf0f0f0f0) >> 4);
    bits = ((bits & 0x00ff00ff) << 8) + ((bits & 0xff00ff00) >> 8);
    return bits;
}

float2 hammersley(int i, int count)
{
    return float2(frac((float)i / count), reverse_bits(i % count) * 2.3283064365386963e-10f);
}

// half vector for a random number, distributed like ggx
float3 importance_sample_ggx(float2 random, float a2, float3 N)
{
    float phi = 2.0f * PI * random.x;
    float cosTheta = sqrt((1.0f - random.y) / (1.0f + (a2 - 1.0f) * random.y));
    float sinTheta = sqrt(1.0f - cosTheta * cosTheta);
    float3 H = float3(sinTheta * cos(phi), sinTheta * sin(phi), cosTheta);
    float3 up = abs(N.z) < 0.999f ? float3(0.0f, 0.0f, 1.0f) : float3(1.0f, 0.0f, 0.0f);
    float3 tangentX = normalize(cross(up, N));
    float3 tangentY = cross(N, tangentX);
    return tangentX * H.x + tangentY * H.y + N * H.z;
}

// two halves of the environment, slice 0 = +y, slice 1 = -y
float3 sample_paraboloid(float3 dir, float mip)
{
    float2 uv = dir.y <= 0.0f ? dir.xz / 2.4f / (1.0f - dir.y) + 0.5f : -dir.xz / 2.4f / (dir.y + 1.0f) + 0.5f;
    return dualparaboloidTex.SampleLevel(LinearSampler, float3(1.0f - uv, dir.y <= 0.0f ? 1.0f : 0.0f), mip).xyz;
}

// one sample of the GGX distribution; the mip map level follows from the size of the area the sample stands for
float3 sample_ggx(int i, int count, float3 N, float roughness, float a2)
{
    float3 H = importance_sample_ggx(hammersley(i, count), a2, N);
    float3 L = 2.0f * dot(N, H) * H - N;
    float3 color = 0.0f;
    [branch] if (saturate(dot(N, L)) > 0.0f)
    {
        float NdotH = saturate(dot(N, H));
        float LdotH = saturate(dot(L, H));
        float lowestMip = roughness * 3.0f;
        float D = a2 == 0.0f ? 1.0f : ggx(NdotH, a2);
        float pdf = D * NdotH / (4.0f * LdotH);
        float sampleArea = 1.0f / (count * pdf);
        float texelArea = 4.0f * PI / (2.0f * 128.0f * 128.0f);
        float mip = 0.5f * log2(sampleArea / texelArea);
        mip = min(max(lowestMip, mip), 3.0f);
        mip = roughness < 0.1f ? 0.0f : mip;
        color = sample_paraboloid(L, mip);
    }
    return color;
}

// direction of a texel in unwrapTex: the six sides with 128 x 128 pixels next to each other
float3 unwrap_direction(float2 texel)
{
    float face = floor(texel.x / 128.0f);
    float2 uv;
    uv.x = (texel.x + 0.5f) / 128.0f - face;
    uv.y = 1.0f - (texel.y + 0.5f) / 128.0f;
    uv = uv * 2.0f - 1.0f;
    float3 s = sign(float3(0.5f, 2.5f, 4.5f) - face);
    float3 dir;
    if (face < 1.5f)
        dir = float3(s.x, uv.y, -s.x * uv.x);
    else if (face < 3.5f)
        dir = float3(uv.x, s.y, -s.y * uv.y);
    else
        dir = float3(s.z * uv.x, uv.y, s.z);
    return normalize(dir);
}

// samples: xy = texel of unwrapTex, zw = factors of the weight
float3 sample_texel(int i, float3 N, float a2)
{
    float3 L = unwrap_direction(samples[i].xy);
    float NdotL = saturate(dot(L, N));
    float NdotH = saturate(dot(N, normalize(L + N)));
    float d = max(NdotH * NdotH * (a2 - 1.0f) + 1.0f, 0.001f);
    float D = a2 / (d * d * PI);
    float3 light = unwrapTex.Load(int3(samples[i].xy, 0)).xyz;
    float solidAngle = pow(dot(L, L), -1.5f) * (24.0f / (128.0f * 128.0f));
    return D * light * NdotL * solidAngle * (samples[i].z * samples[i].w * (2.0f / (3.0f * PI * PI)));
}

// environment for the direction N: average of texelCount texels from the table and ggxCount samples of the distribution
float3 filter_environment(float3 N, float roughness, int ggxCount, int texelCount)
{
    float a = roughness * roughness;
    float a2 = a * a;
    float count1 = 0.0f;
    float3 sum1 = 0.0f;
    for (int i = 0; i < texelCount; i++)
    {
        float3 color = sample_texel(i, N, a2);
        count1 += 1.0f;
        sum1 += color;
    }
    float count2 = 0.0f;
    float3 sum2 = 0.0f;
    for (int j = 0; j < ggxCount; j++)
    {
        float3 color = sample_ggx(j, ggxCount, N, roughness, a2);
        count2 += 1.0f;
        sum2 += color;
    }
    sum1 = count1 > 0.0f ? sum1 / count1 : sum1;
    sum2 = count2 > 0.0f ? sum2 / count2 : sum2;
    return sum1 * texelCount / (texelCount + ggxCount) + sum2 * ggxCount / (texelCount + ggxCount);
}

float4 ps_filter(VS_OUTPUT IN) : SV_Target
{
    float roughness = 1.0f - rougness;
    int ggxCount = numSamples;
    int texelCount = numSamples;
    if (roughness <= 0.0f)
    {
        ggxCount = 4;
        texelCount = 0;
    }
    bool range1 = roughness >= 0.1f && roughness <= 0.3f;
    bool range2 = roughness >= 0.3f && roughness <= 0.6f;
    bool range3 = roughness >= 0.6f && roughness <= 0.8f;
    bool range4 = roughness >= 0.9f;
    if (range1 || range4 || range3 || range2)
    {
        ggxCount = 128;
        texelCount = 0;
    }
    roughness *= roughness;
    return float4(filter_environment(normalize(IN.direction), roughness, ggxCount, texelCount), 1.0f);
}

VS_OUTPUT_SPHERE vs_sphere(VS_INPUT_COLOR IN)
{
    VS_OUTPUT_SPHERE OUT;
    OUT.color = IN.color;
    OUT.normal = normalize(IN.position - center.xyz);
    OUT.position = mul(float4(IN.position, 1.0f), ViewProjection);
    return OUT;
}

float4 ps_sphere(VS_OUTPUT_SPHERE IN) : SV_Target
{
    int ggxCount = numSamples;
    int texelCount = numSamples;
    if (rougness <= 0.0f)
    {
        ggxCount = 4;
        texelCount = 0;
    }
    if (rougness >= 1.0f)
    {
        ggxCount = 0;
        texelCount = 64;
    }
    return float4(filter_environment(normalize(IN.normal), rougness, ggxCount, texelCount), 1.0f);
}

VS_OUTPUT vs_long_lat(VS_INPUT_SCREEN IN)
{
    VS_OUTPUT OUT;
    OUT.direction = float3(IN.position.xy * 0.5f + 0.5f, 0.0f);
    OUT.position = float4(IN.position.xy, 0.0f, 1.0f);
    OUT.color = 0.0f;
    return OUT;
}

// the cube map as a picture with longitude and latitude
float4 ps_long_lat(VS_OUTPUT IN) : SV_Target
{
    float theta = (1.0f - IN.direction.y) * PI;
    float phi = IN.direction.x * 2.0f * PI;
    float3 dir = float3(sin(theta) * cos(phi), cos(theta), -sin(theta) * sin(phi));
    return float4(skyTexture.SampleLevel(skySampler, dir, sampleLevel).xyz, 1.0f);
}

// cube map to dual paraboloid map, slice 0 = +y, slice 1 = -y
[numthreads(32, 32, 1)]
void cs_paraboloid(uint3 id : SV_DispatchThreadID)
{
    uint width, height, slices;
    dualparaboloidUAV.GetDimensions(width, height, slices);
    float2 uv = (float2)id.xy / float2(width, height) - 0.5f;
    float3 N = normalize(float3(uv.x * 2.4f, 1.0f, uv.y * 2.4f));
    float3 V = float3(0.0f, 1.0f, 0.0f);
    float3 dir = 2.0f * N * dot(V, N) - V;
    dualparaboloidUAV[uint3(id.xy, 0)] = skyTexture.SampleLevel(skySampler, normalize(dir), 0.0f).xyz;
    V = float3(0.0f, -1.0f, 0.0f);
    dir = 2.0f * N * dot(V, N) - V;
    dualparaboloidUAV[uint3(id.xy, 1)] = skyTexture.SampleLevel(skySampler, normalize(dir), 0.0f).xyz;
}

groupshared float lum[256];

float luminance(float3 c) { return dot(c, float3(0.2126f, 0.7152f, 0.0722f)); }

// average brightness of every row (slice 0 and 2) and column (slice 1 and 3)
[numthreads(256, 1, 1)]
void cs_rows(uint3 groupId : SV_GroupID, uint3 inGroup : SV_GroupThreadID, uint3 id : SV_DispatchThreadID)
{
    lum[inGroup.x] = luminance(dualparaboloid.Load(int4(id, 0)).xyz);
    GroupMemoryBarrierWithGroupSync();
    [branch] if (inGroup.x == 0)
    {
        uint slice = groupId.z * 2;
        float sum = 0.0f;
        [loop] for (int i = 0; i < 256; i++)
            sum += lum[i] / 256.0f;
        lumUAV[uint3(groupId.x + groupId.y, 0, slice)] = sum;
    }
}

[numthreads(1, 256, 1)]
void cs_columns(uint3 groupId : SV_GroupID, uint3 inGroup : SV_GroupThreadID, uint3 id : SV_DispatchThreadID)
{
    lum[inGroup.y] = luminance(dualparaboloid.Load(int4(id, 0)).xyz);
    GroupMemoryBarrierWithGroupSync();
    [branch] if (inGroup.y == 0)
    {
        uint slice = groupId.z * 2 + 1;
        float sum = 0.0f;
        [loop] for (int i = 0; i < 256; i++)
            sum += lum[i] / 256.0f;
        lumUAV[uint3(groupId.x + groupId.y, 0, slice)] = sum;
    }
}

// next mip map level: average of 7 x 7 texels
[numthreads(16, 16, 1)]
void cs_mipmap(uint3 id : SV_DispatchThreadID)
{
    [loop] for (int slice = 0; slice < 2; slice++)
    {
        float3 sum = 0.0f;
        [loop] for (int y = -3; y <= 3; y++)
            [loop] for (int x = -3; x <= 3; x++)
                sum += dualparaboloid.Load(int4(id.xy * 2 + int2(x, y), slice, 0)).xyz;
        dualparaboloidUAV[uint3(id.xy, slice)] = sum / 49.0f;
    }
}

technique Render
{
    pass P0
    {
        AlphaBlendEnable = false;
        ZEnable = true;
        ZWriteEnable = false;
        CullMode = None;
        VertexShader = compile vs_5_0 vs_main();
        PixelShader = compile ps_5_0 ps_main();
    }
}

technique Filter
{
    pass P0
    {
        AlphaBlendEnable = false;
        ZEnable = false;
        ZWriteEnable = false;
        CullMode = None;
        VertexShader = compile vs_5_0 vs_side();
        PixelShader = compile ps_5_0 ps_filter();
    }
}

technique RenderIS
{
    pass P0
    {
        AlphaBlendEnable = false;
        ZEnable = true;
        ZWriteEnable = true;
        CullMode = None;
        VertexShader = compile vs_5_0 vs_sphere();
        PixelShader = compile ps_5_0 ps_sphere();
    }
}

technique RenderLongLatMap
{
    pass P0
    {
        AlphaBlendEnable = false;
        ZEnable = true;
        ZWriteEnable = true;
        CullMode = None;
        VertexShader = compile vs_5_0 vs_long_lat();
        PixelShader = compile ps_5_0 ps_long_lat();
    }
}

technique ToDualparaboloid
{
    pass p0
    {
        ComputeShader = compile cs_5_0 cs_paraboloid();
    }
}

technique DualparaboloidLumH
{
    pass p0
    {
        ComputeShader = compile cs_5_0 cs_rows();
    }
}

technique DualparaboloidLumV
{
    pass p0
    {
        ComputeShader = compile cs_5_0 cs_columns();
    }
}

technique DualparaboloidMipmaps
{
    pass p0
    {
        ComputeShader = compile cs_5_0 cs_mipmap();
    }
}
