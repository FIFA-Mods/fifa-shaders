// skydome.fx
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

Texture2D diffuseTexture;

float4 PixelOutputConstants = { 1.0f, 1.0f, 1.0f, 1.0f };

cbuffer XTransform
{
    float4x4 ViewProjection : ViewProjection;
    float4 EyePt : EyePt = { 0.0f, 0.0f, 0.0f, 0.0f };
};

int useLatLongUV = 0;
float lightprobe_sky_scale = 1.0f;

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

static const float PI = 3.14159265f;

// texture with latitude and longitude, more detail near the top
float2 lat_long_uv(float3 position)
{
    float3 dir = normalize(float3(position.x, max(position.y, 0.0f), position.z));
    dir.y = saturate((dir.y + 0.2f) / 1.2f);
    float2 uv;
    uv.x = (atan2(dir.x, -dir.z) + PI) / (2.0f * PI) + 0.11f;
    if (uv.x > 1.0f)
        uv.x -= 1.0f;
    uv.y = acos(dir.y) * (2.0f / PI);
    uv.y *= uv.y;
    return uv;
}

// the sky dome moves with the camera
VS_OUTPUT vs_main(VS_INPUT IN)
{
    VS_OUTPUT OUT;
    OUT.uv = useLatLongUV ? lat_long_uv(IN.position) : IN.uv;
    OUT.position = mul(float4(IN.position + EyePt.xyz, 1.0f), ViewProjection);
    return OUT;
}

float4 ps_main(VS_OUTPUT IN) : SV_TARGET
{
    float3 sky = diffuseTexture.Sample(Sampler_LinearWrap, IN.uv).xyz;
    sky *= useLatLongUV ? lightprobe_sky_scale : 1.0f;
    return float4(sky * PixelOutputConstants.x, 1.0f);
}

technique textured
{
    pass P0
    {
        AlphaBlendEnable = false;
        ZEnable = true;
        ZWriteEnable = false;
        CullMode = CW;
        VertexShader = compile vs_5_0 vs_main();
        PixelShader = compile ps_5_0 ps_main();
    }
}
