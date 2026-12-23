// texcomp.fx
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

Texture2D texcomp_tex0;

SamplerState sampler0 = sampler_state
{
    MinFilter = Point;
    MagFilter = Point;
    MipFilter = Point;
    AddressU = Clamp;
    AddressV = Clamp;
};

Texture2D texcomp_tex1;

SamplerState sampler1 = sampler_state
{
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = Linear;
    AddressU = Border;
    AddressV = Border;
};

float2 HalfTexelOffset : global = { 0.0f, 0.0f };
float4 recolorCustomColorPri : global = { 1.0f, 0.0f, 0.0f, 1.0f };
float4 recolorCustomColorSec : global = { 0.0f, 1.0f, 0.0f, 1.0f };
float4 recolorCustomColorTer : global = { 0.0f, 0.0f, 1.0f, 1.0f };
float4 recolourMult : global = { 1.0f, 1.0f, 1.0f, 1.0f };
float4 samplerBounds0 : global = { 0.0f, 0.0f, 1.0f, 1.0f };
float4 samplerBounds1 : global = { 0.0f, 0.0f, 1.0f, 1.0f };

struct VS_INPUT
{
    float4 position : POSITION0;         // xy = position, zw = uv
};

struct VS_OUTPUT
{
    float2 uv : TEXCOORD0;
    float4 position : SV_POSITION;
};

VS_OUTPUT vs_main(VS_INPUT IN)
{
    VS_OUTPUT OUT;
    OUT.uv = IN.position.zw;
    OUT.position = float4(IN.position.xy, 0.0f, 1.0f);
    return OUT;
}

// part of a texture: bounds = left, top, right, bottom
float2 bounded_uv(float2 uv, float4 bounds)
{
    return (uv - bounds.xy) / (bounds.zw - bounds.xy);
}

float4 ps_main(VS_OUTPUT IN) : SV_TARGET
{
    float2 uv = IN.uv + HalfTexelOffset;
    // first texture: masks for the three custom colours
    float4 result = texcomp_tex0.Sample(sampler0, bounded_uv(uv, samplerBounds0));
    result.xyz = mul(result.xyz, float3x3(recolorCustomColorPri.xyz, recolorCustomColorSec.xyz, recolorCustomColorTer.xyz));
    // second texture on top
    float4 top = texcomp_tex1.Sample(sampler1, bounded_uv(uv, samplerBounds1));
    result.xyz = lerp(result.xyz, top.xyz * recolourMult.xyz, top.w);
    return result;
}

technique simple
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
