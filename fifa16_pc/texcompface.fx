// texcompface.fx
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
Texture2D texcomp_tex1;
Texture2D texcomp_tex2;
Texture2D texcomp_tex3;

SamplerState PointSampler = sampler_state
{
    MinFilter = Point;
    MagFilter = Point;
    MipFilter = Point;
    AddressU = Clamp;
    AddressV = Clamp;
};

SamplerState LinearBorderSampler = sampler_state
{
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = Linear;
    AddressU = Border;
    AddressV = Border;
};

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

// three pictures on top of the first one
float4 ps_main(VS_OUTPUT IN) : SV_TARGET
{
    float3 color = texcomp_tex0.Sample(PointSampler, IN.uv).xyz;
    float4 top = texcomp_tex1.Sample(LinearBorderSampler, IN.uv);
    color = lerp(color, top.xyz, top.w);
    top = texcomp_tex2.Sample(LinearBorderSampler, IN.uv);
    color = lerp(color, top.xyz, top.w);
    top = texcomp_tex3.Sample(LinearBorderSampler, IN.uv);
    color = lerp(color, top.xyz, top.w);
    return float4(color, 1.0f);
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
