// crowd_seatsdepth.fx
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
float4 StadiumBoundsMin;
float4 StadiumBoundsDim;

Texture2D depthTexture;

SamplerState depthSampler = sampler_state
{
    MinFilter = Linear;
    MagFilter = Point;
    MipFilter = Point;
    AddressU = Clamp;
    AddressV = Clamp;
};

struct VS_INPUT
{
    float3 position : POSITION0;
    uint vertexId : SV_VertexID;
};

struct VS_OUTPUT
{
    float4 position : SV_POSITION;
    float2 depth : TEXCOORD0;       // z and w
    float2 uv : TEXCOORD1;
};

// every seat is one point, moved to the centre of a pixel of the 1024 x 1024 map
VS_OUTPUT vs_main(VS_INPUT IN)
{
    VS_OUTPUT OUT;
    float4 position = mul(float4(IN.position, 1.0f), ViewProjection);
    position.xy = (floor(position.xy * 512.0f) + 0.5f) / 512.0f;
    OUT.position = position;
    OUT.depth = position.zw;
    OUT.uv = position.xy * float2(0.5f, -0.5f) + 0.5f;
    return OUT;
}

float4 ps_main(VS_OUTPUT IN) : SV_Target
{
    // only seats that are not behind something else
    float depth = depthTexture.Sample(depthSampler, IN.uv).x;
    float seatDepth = IN.depth.x / IN.depth.y;
    if (depth + 0.03f >= seatDepth)
        discard;
    return float4(IN.depth.xxx, 1.0f);
}

technique seatsdepth
{
    pass p0
    {
        AlphaBlendEnable = false;
        ZEnable = true;
        ZWriteEnable = true;
        ZFunc = Less;
        CullMode = None;
        VertexShader = compile vs_5_0 vs_main();
        PixelShader = compile ps_5_0 ps_main();
    }
}
