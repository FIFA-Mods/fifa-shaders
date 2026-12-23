// linflag.fx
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

cbuffer CoverageMap < string MATERIAL = "true"; >
{
    float4 coveragemap_param_0 : global = { 0.0f, 1.0f, 0.0f, 0.0f };
    float4 coveragemap_param_1 : global = { 1.0f, 1.0f, 0.0f, 0.0f };
};

float lgtMap_useDynamicEncoding : global = 1.0f;

Texture2DArray coverageMap;

float4x4 World : World;
float4x4 ViewProjection : ViewProjection;

Texture2D diffuseTexture;

SamplerState diffuseTextureSampler = sampler_state
{
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = Linear;
    AddressU = Wrap;
    AddressV = Wrap;
};

struct VS_INPUT
{
    float3 position : POSITION0;
    float2 uv : TEXCOORD0;
};

struct VS_OUTPUT
{
    float2 uv : TEXCOORD0;
    float3 worldPos : TEXCOORD1;
    float4 position : SV_POSITION;
};

VS_OUTPUT vs_main(VS_INPUT IN)
{
    VS_OUTPUT OUT;
    OUT.uv = IN.uv;
    float4 worldPos = mul(float4(IN.position, 1.0f), World);
    OUT.worldPos = worldPos.xyz;
    OUT.position = mul(worldPos, ViewProjection);
    return OUT;
}

// light on the pitch: the position is projected to the ground along coveragemap_param_0, the map is 14000 units wide
// layer 0 = RGB / A encoded, layer 1 = added light
float4 pitch_light(float3 worldPos)
{
    float2 ground = -worldPos.y / coveragemap_param_0.y * coveragemap_param_0.zx + worldPos.zx;
    float2 uv = ground / 14000.0f + 0.5f;
    float4 base = coverageMap.Sample(Sampler_LinearClamp, float3(uv, 0.0f));
    float4 light = coverageMap.Sample(Sampler_LinearClamp, float3(uv, 1.0f));
    light *= light;
    light.xyz *= 2.0f;
    base.xyz *= 1.0f / max(base.w, 0.0001f);
    base.xyz *= base.xyz;
    return light + base;
}

float4 ps_main(VS_OUTPUT IN) : SV_TARGET
{
    float4 light = pitch_light(IN.worldPos);
    float4 color = diffuseTexture.Sample(diffuseTextureSampler, IN.uv);
    color.xyz *= color.xyz;
    return light * color;
}

technique textured
{
    pass P0
    {
        AlphaBlendEnable = false;
        ColorWriteEnable = 7;
        ZEnable = true;
        ZWriteEnable = true;
        CullMode = None;
        VertexShader = compile vs_5_0 vs_main();
        PixelShader = compile ps_5_0 ps_main();
    }
}
