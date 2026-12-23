// lightmapgen_shadow.fx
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

cbuffer GenericCB_SHARED : register(b0)
{
    float4x4 ViewProjection;
    float4x4 ViewInverse;
    float4 EyePt;
    float4 Time : Time = { 0.0f, 0.0f, 0.0f, 0.0f };
};

cbuffer GenericPerDrawCallCB_SHARED : register(b1)
{
    float4x4 WorldViewProjection : WorldViewProjection;
    float4x4 World : World;
};

cbuffer PerStadium < string UNMANAGED = "true"; >
{
    int bakingLightprobe = 0;
    int hwLevelOfDetails = 3;
    int pitchSprayEnabled = 1;
};

Texture2D diffuseTexture;

float4x4 LightViewProj1;
float map_bias : global = 0.0f;

struct VS_INPUT
{
    float3 position : POSITION0;
    float2 uv : TEXCOORD0;
};

struct VS_OUTPUT
{
    float2 uv : TEXCOORD0;
    float4 position : SV_POSITION;
};

VS_OUTPUT vs_main(VS_INPUT IN)
{
    VS_OUTPUT OUT;
    OUT.uv = IN.uv;
    float4 worldPos = mul(float4(IN.position, 1.0f), World);
    OUT.position = mul(worldPos, LightViewProj1);
    OUT.position.z += map_bias * OUT.position.w;
    return OUT;
}

float ps_alphakill(VS_OUTPUT IN) : SV_Depth
{
    clip(diffuseTexture.Sample(Sampler_LinearWrap, IN.uv).w - 224.0f / 255.0f);
    return IN.position.z / IN.position.w;
}

float ps_alphadepth(VS_OUTPUT IN) : SV_Depth
{
    clip(diffuseTexture.Sample(Sampler_LinearWrap, IN.uv).w - 1.0f / 255.0f);
    return IN.position.z / IN.position.w;
}

technique alphakill
{
    pass p0
    {
        AlphaBlendEnable = false;
        ColorWriteEnable = 0;
        ZEnable = true;
        ZWriteEnable = true;
        ZFunc = Less;
        CullMode = None;
        VertexShader = compile vs_5_0 vs_main();
        PixelShader = compile ps_5_0 ps_alphakill();
    }
}

technique alphadepth
{
    pass p0
    {
        AlphaBlendEnable = false;
        ColorWriteEnable = 0;
        ZEnable = true;
        ZWriteEnable = true;
        ZFunc = Less;
        CullMode = None;
        VertexShader = compile vs_5_0 vs_main();
        PixelShader = compile ps_5_0 ps_alphadepth();
    }
}
