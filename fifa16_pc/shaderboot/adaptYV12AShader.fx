// adaptYV12AShader.fx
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

SamplerState ySampler = sampler_state
{
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = Linear;
    AddressU = Wrap;
    AddressV = Wrap;
};

Texture2D texture1;

SamplerState uSampler = sampler_state
{
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = Linear;
    AddressU = Wrap;
    AddressV = Wrap;
};

Texture2D texture2;

SamplerState vSampler = sampler_state
{
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = Linear;
    AddressU = Wrap;
    AddressV = Wrap;
};

Texture2D texture3;

SamplerState aSampler = sampler_state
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
    float3 uv : TEXCOORD0;
    float4 color : COLOR0;
};

struct VS_OUTPUT
{
    float4 uv : TEXCOORD0;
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
    OUT.uv = float4(IN.uv, 1.0f);
    OUT.position = transform(IN.position);
    return OUT;
}

// video colours (Y, U, V with 16..235 range) to RGB
float3 yuv_to_rgb(float3 yuv)
{
    yuv += float3(-0.062745f, -0.50196f, -0.50196f);
    float3 rgb;
    rgb.x = dot(yuv, float3(1.1641444f, -0.0017889f, 1.5957862f));
    rgb.y = dot(yuv, float3(1.1641444f, -0.3914428f, -0.8134821f));
    rgb.z = dot(yuv, float3(1.1641444f, 2.0178256f, -0.0012458f));
    return rgb;
}

float4 ps_main(VS_OUTPUT IN) : SV_Target
{
    float4 result;
    result.w = (texture3.Sample(aSampler, IN.uv.xy).x - 0.062745f) * 1.1641444f;
    result.xyz = yuv_to_rgb(float3(texture0.Sample(ySampler, IN.uv.xy).x, texture1.Sample(uSampler, IN.uv.xy).x, texture2.Sample(vSampler, IN.uv.xy).x));
    return result;
}

technique tec0
{
    pass P0
    {
        VertexShader = compile vs_4_0 vs_main();
        PixelShader = compile ps_4_0 ps_main();
    }
}
