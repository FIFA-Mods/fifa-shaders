// crowd_nonpersistentdepth.fx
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

float4x4 World : crowd;
float4x4 ViewProjection : crowd;

struct VS_INPUT
{
    float3 position : POSITION0;
};

struct PS_INPUT
{
    float4 position : SV_POSITION;
};

float4 vs_main(VS_INPUT IN) : SV_POSITION
{
    return mul(mul(float4(IN.position, 1.0f), World), ViewProjection);
}

// only the depth is needed
float4 ps_main(PS_INPUT IN) : SV_Target
{
    return 0.0f;
}

technique nonpersistentdepth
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
        PixelShader = compile ps_5_0 ps_main();
    }
}
