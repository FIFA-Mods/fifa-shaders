// lightmapgen_area.fx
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

float4 PixelOutputConstants = { 1.0f, 1.0f, 1.0f, 1.0f };
float4x4 World : World;
float4 areaLightCorners[16] : lmgen;
float4 areaLightColors[4] : lmgen;

Texture2D shadowMap;

SamplerComparisonState SHADOWMAP_SAMPLER_CMP = sampler_state
{
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = Point;
    AddressU = Clamp;
    AddressV = Clamp;
    ComparisonFunc = LessEqual;
};

SamplerComparisonState SHADOWMAP_SAMPLER_GATHERCMP = sampler_state
{
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = Point;
    AddressU = Clamp;
    AddressV = Clamp;
    ComparisonFunc = Greater;
};

cbuffer ShadowMapParams
{
    float4x4 LightViewProj1;
    float4 offsetsize = { 0.0f, 0.0f, 1.0f, 1.0f };
    int selfShadowEnable = 1;
};

float4 shadow_param_0 = { 1.0f, 0.017f, 0.0f, 0.0f };

Texture2D shadowAlphaTexture;

SamplerState shadowAlphaSampler = sampler_state
{
    MinFilter = Point;
    MagFilter = Point;
    MipFilter = None;
    AddressU = Clamp;
    AddressV = Clamp;
};

Texture2D shadowAlphaDepthTexture;

SamplerState shadowAlphaDepthSampler = sampler_state
{
    MinFilter = Point;
    MagFilter = Point;
    MipFilter = None;
    AddressU = Clamp;
    AddressV = Clamp;
};

float shadowAlphaStrength : global;

struct VS_INPUT
{
    float4 position : POSITION0;
    float4 normal : NORMAL0;
    float2 uvLightmap : TEXCOORD1;
};

struct VS_OUTPUT
{
    float3 normal : NORMAL0;
    float3 worldPos : TEXCOORD1;
    float4 shadowPos : TEXCOORD2;
    float4 position : SV_POSITION;
};

struct VS_INPUT_NORMALMAP
{
    float4 position : POSITION0;
    float4 normal : NORMAL0;
    float4 tangent : TANGENT0;
    float2 uvLightmap : TEXCOORD1;
};

struct VS_OUTPUT_NORMALMAP
{
    float3 normal : NORMAL0;
    float3 tangent : TANGENT0;
    float3 binormal : BINORMAL0;
    float3 worldPos : TEXCOORD1;
    float4 shadowPos : TEXCOORD2;
    float4 position : SV_POSITION;
};

struct PS_OUTPUT
{
    float4 light : SV_TARGET;
    float4 direction : SV_TARGET1;
};

// position in the shadow map: xy = uv, z = depth
float4 shadow_position(float4 worldPos)
{
    float3 pos = mul(worldPos, LightViewProj1).xyz;
    pos.xy = pos.xy * float2(0.5f, -0.5f) + 0.5f;
    return float4(pos.xy * offsetsize.zw + offsetsize.xy, pos.z, 1.0f);
}

// draws into the light map: the position is the light map uv
VS_OUTPUT vs_main(VS_INPUT IN)
{
    VS_OUTPUT OUT;
    OUT.normal = normalize(mul(IN.normal.xyz, (float3x3)World));
    float4 worldPos = mul(IN.position, World);
    OUT.worldPos = worldPos.xyz;
    OUT.shadowPos = shadow_position(worldPos);
    OUT.position = float4(IN.uvLightmap * float2(2.0f, -2.0f) + float2(-1.0f, 1.0f), 0.5f, 1.0f);
    return OUT;
}

VS_OUTPUT_NORMALMAP vs_normalmap(VS_INPUT_NORMALMAP IN)
{
    VS_OUTPUT_NORMALMAP OUT;
    OUT.normal = normalize(mul(IN.normal.xyz, (float3x3)World));
    OUT.tangent = normalize(mul(IN.tangent.xyz, (float3x3)World));
    float3 binormal = normalize(cross(IN.tangent.xyz, IN.normal.xyz));
    OUT.binormal = normalize(mul(binormal, (float3x3)World));
    float4 worldPos = mul(IN.position, World);
    OUT.worldPos = worldPos.xyz;
    OUT.shadowPos = shadow_position(worldPos);
    OUT.position = float4(IN.uvLightmap * float2(2.0f, -2.0f) + float2(-1.0f, 1.0f), 0.5f, 1.0f);
    return OUT;
}

static const float3 directions[3] = {
    float3(-1.0f / sqrt(6.0f), -1.0f / sqrt(2.0f), 1.0f / sqrt(3.0f)),
    float3(-1.0f / sqrt(2.0f), 1.0f / sqrt(2.0f), 1.0f / sqrt(3.0f)),
    float3(sqrt(2.0f / 3.0f), 0.0f, 1.0f / sqrt(3.0f))
};

// one edge of the polygon in Lambert's formula: angle between the directions * cosine between surface and edge plane
float edge(float3 a, float3 b, float3 N)
{
    return acos(clamp(dot(a, b), -1.0f, 1.0f)) * dot(N, normalize(cross(a, b)));
}

// the four edges of a rectangle with the corners p0..p3
float4 area_edges(float3 pos, float3 N, float3 p0, float3 p1, float3 p2, float3 p3)
{
    float4 edges;
    float3 a = normalize(p0 - pos);
    float3 b = normalize(p1 - pos);
    edges.x = edge(a, b, N);
    float3 c = normalize(p2 - pos);
    edges.y = edge(b, c, N);
    float3 d = normalize(p3 - pos);
    edges.z = edge(c, d, N);
    edges.w = edge(d, a, N);
    return edges;
}

// more than 0 in front of the rectangle
float area_side(float3 pos, float3 p0, float3 p1, float3 p3)
{
    return dot(pos - p0, cross(p3 - p0, p1 - p0));
}

float area_light(float4 edges, float side)
{
    float sum = edges.x + edges.y + edges.z + edges.w;
    sum *= side > 0.0f;
    return max(sum * 0.5f, 0.0f);
}

// the light map stores the square root of half of the light
PS_OUTPUT ps_main(VS_OUTPUT IN)
{
    PS_OUTPUT OUT;
    float3 light = 0.0f;
    [loop] for (int i = 0; i < 4; i++)
    {
        float3 p0 = areaLightCorners[i * 4].xyz;
        float3 p1 = areaLightCorners[i * 4 + 1].xyz;
        float3 p2 = areaLightCorners[i * 4 + 2].xyz;
        float3 p3 = areaLightCorners[i * 4 + 3].xyz;
        float4 edges = area_edges(IN.worldPos, IN.normal, p0, p1, p2, p3);
        float side = area_side(IN.worldPos, p0, p1, p3);
        float amount = area_light(edges, side);
        float4 color = areaLightColors[i] * areaLightColors[i];
        light += amount * color.xyz * color.w;
    }
    OUT.light = sqrt(float4(min(light * 0.5f, 1.0f), 1.0f / 255.0f));
    return OUT;
}

// direction = how much light arrives from three directions
PS_OUTPUT ps_normalmap(VS_OUTPUT_NORMALMAP IN)
{
    PS_OUTPUT OUT;
    float amount[3] = { 0.0f, 0.0f, 0.0f };
    float3 light = 0.0f;
    int count = 0;
    [loop] for (int i = 0; i < 4; i++)
    {
        [branch] if (areaLightColors[i].w <= 0.0f)
            continue;
        float3 p0 = areaLightCorners[i * 4].xyz;
        float3 p1 = areaLightCorners[i * 4 + 1].xyz;
        float3 p2 = areaLightCorners[i * 4 + 2].xyz;
        float3 p3 = areaLightCorners[i * 4 + 3].xyz;
        float side = area_side(IN.worldPos, p0, p1, p3);

        float3 dir = normalize((p0 + p1 + p2 + p3) * 0.25f - IN.worldPos);
        float3 L = float3(dot(dir, IN.tangent), dot(dir, IN.binormal), dot(dir, IN.normal));
        [unroll] for (int j = 0; j < 3; j++)
            amount[j] += max(dot(L, directions[j]), 0.0f);

        float4 edges = area_edges(IN.worldPos, IN.normal, p0, p1, p2, p3);
        float strength = area_light(edges, side);
        float4 color = areaLightColors[i] * areaLightColors[i];
        light += strength * color.xyz * color.w;
        if (areaLightColors[i].w > 0.0f)
            count++;
    }
    OUT.light = float4(light / count * 0.5f, 1.0f);
    OUT.direction = float4(float3(amount[0], amount[1], amount[2]) * 0.5f + 0.5f, 1.0f);
    return OUT;
}

technique arealight
{
    pass P0
    {
        AlphaBlendEnable = true;
        SrcBlend = One;
        DestBlend = One;
        ZEnable = false;
        ZWriteEnable = false;
        CullMode = None;
        VertexShader = compile vs_5_0 vs_main();
        PixelShader = compile ps_5_0 ps_main();
    }
}

technique arealight_normalmap
{
    pass P0
    {
        AlphaBlendEnable = true;
        SrcBlend = One;
        DestBlend = One;
        ZEnable = false;
        ZWriteEnable = false;
        CullMode = None;
        VertexShader = compile vs_5_0 vs_normalmap();
        PixelShader = compile ps_5_0 ps_normalmap();
    }
}
