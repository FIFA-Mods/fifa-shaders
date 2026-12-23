// env_ColorOnly_Alpha.fx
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
float4x4 ViewProjection : ViewProjection;
float4 env_mtl_color : global = { 0.5f, 0.5f, 0.5f, 0.5f };
float env_mtl_alphamultiplier : global = 1.0f;

struct VS_INPUT
{
    float4 position : POSITION0;
};

struct PS_INPUT
{
    float4 position : SV_POSITION;
};

float4 vs_main(VS_INPUT IN) : SV_POSITION
{
    return mul(float4(IN.position.xyz, 1.0f), ViewProjection);
}

float4 ps_main(PS_INPUT IN) : SV_TARGET
{
    return float4(env_mtl_color.xyz, env_mtl_color.w * env_mtl_alphamultiplier);
}

technique ColorOnlyAlpha
{
    pass P0
    {
        AlphaBlendEnable = true;
        SrcBlend = SrcAlpha;
        DestBlend = InvSrcAlpha;
        ColorWriteEnable = 7;
        ZEnable = true;
        ZWriteEnable = true;
        CullMode = CW;
        VertexShader = compile vs_5_0 vs_main();
        PixelShader = compile ps_5_0 ps_main();
    }
}
