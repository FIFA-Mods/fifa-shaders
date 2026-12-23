// adaptCustomRenderableShader.fx
// build: tools/fxtool.py build (D3DCompiler_46) - output is byte-identical to the FIFA 16 .fxo

string Convention = "tiburon";
string MaterialSemantic = "yes";

cbuffer XForm
{
    float4x4 World : WORLD;
    float4x4 View : VIEW;
    float4x4 Projection : PROJECTION;
};

float nv3dApparentDepth : global = 1000.0f;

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

Texture2D texture0;

SamplerState sampler0 = sampler_state
{
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = Linear;
    AddressU = Clamp;
    AddressV = Clamp;
};

struct VS_INPUT
{
    float3 position : POSITION0;
    float3 uv : TEXCOORD0;               // x = -65536: no texture
    float4 color : COLOR0;
};

struct VS_OUTPUT
{
    float4 uv : TEXCOORD0;               // w = 1 with, 0 without texture
    float4 color : TEXCOORD1;
    float4 position : SV_POSITION;
};

float4 transform(float3 position)
{
    float3 pos = mul(World, float4(position, 1.0f)).xyz;
    pos = mul(View, float4(pos, 1.0f)).xyz;
    return mul(Projection, float4(pos, 1.0f));
}

VS_OUTPUT vs_main(VS_INPUT IN)
{
    VS_OUTPUT OUT;
    OUT.uv = IN.uv.x == -65536.0f ? 0.0f : float4(IN.uv, 1.0f);
    OUT.color = IN.color;
    OUT.position = transform(IN.position);
    return OUT;
}

float4 ps_main(VS_OUTPUT IN) : SV_Target
{
    return lerp(1.0f, texture0.Sample(sampler0, IN.uv.xy), IN.uv.w) * IN.color;
}

technique tec0
{
    pass P0
    {
        VertexShader = compile vs_4_0 vs_main();
        PixelShader = compile ps_4_0 ps_main();
    }
}
