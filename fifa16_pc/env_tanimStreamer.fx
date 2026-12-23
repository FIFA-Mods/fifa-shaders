// env_tanimStreamer.fx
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
float4 EyePt : EyePt = { 0.0f, 0.0f, 0.0f, 0.0f };
float4x4 ViewProjection : ViewProjection;
float4x4 World : World;
float Time : global;
float TimeFactor : streamers_volume;
float4 Color0 : streamers_volume;
float4 Color1 : streamers_volume;
float4 Color2 : streamers_volume;
float2 Tiling : streamers_volume;
float WiggleUVFactor : streamers_volume;
float WiggleTimeFactor : streamers_volume;
float ColorTimeFactor : streamers_volume;
float2 WaveParams : streamers_volume;
float ScaleFactor : streamers_volume;
float SaturationFactor : streamers_volume;

Texture2D diffuse_texture_streamers;

SamplerState colorSampler = sampler_state
{
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = Linear;
    AddressU = Wrap;
    AddressV = Wrap;
};

Texture2D normal_texture_streamers;

SamplerState wiggleSampler = sampler_state
{
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = Linear;
    AddressU = Wrap;
    AddressV = Wrap;
};

Texture2D alpha_texture_streamers;

SamplerState alphaSampler = sampler_state
{
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = Linear;
    AddressU = Wrap;
    AddressV = Wrap;
};

struct VS_INPUT
{
    float4 position : POSITION0;
    float4 normal : NORMAL0;
    float4 color : COLOR0;
    float4 uv : TEXCOORD0;
};

struct VS_OUTPUT
{
    float4 color : COLOR0;
    float4 uv : TEXCOORD0;
    float facing : TEXCOORD1;
    float4 position : SV_POSITION;
};

VS_OUTPUT vs_main(VS_INPUT IN)
{
    VS_OUTPUT OUT;
    // waves to the side
    float3 side = normalize(cross(normalize(float3(IN.normal.x, 0.0f, IN.normal.z)), float3(0.0f, 1.0f, 0.0f)));
    float wave = sin(Time * WaveParams.x + (cos(IN.position.y) + cos(IN.position.x)));
    float3 pos = IN.position.xyz * ScaleFactor + wave * side * WaveParams.y;
    OUT.color = IN.color;
    OUT.uv = IN.uv;
    OUT.facing = dot(normalize(EyePt.xyz - pos), IN.normal.xyz);
    OUT.position = mul(float4(pos, 1.0f), ViewProjection);
    return OUT;
}

float4 ps_main(VS_OUTPUT IN) : SV_TARGET
{
    float time = Time * TimeFactor;
    float2 wiggle = normal_texture_streamers.Sample(wiggleSampler, IN.uv.xy * Tiling + float2(0.0f, frac(time * WiggleTimeFactor))).xy * 2.0f - 1.0f;
    float2 uv = IN.uv.xy * Tiling + float2(0.0f, frac(time * ColorTimeFactor) * 2.0f - 1.0f);
    uv += wiggle * WiggleUVFactor;

    float3 mask = diffuse_texture_streamers.Sample(colorSampler, uv).xyz;
    float coverage = max(mask.x, max(mask.y, mask.z));
    mask = saturate(mask * 10.0f);
    float alpha = coverage * (alpha_texture_streamers.Sample(alphaSampler, IN.uv.xy).x * IN.color.w * IN.facing);

    // the texture contains the amounts of the three colours
    float3 color = (Color0.xyz * mask.x + Color1.xyz * mask.y + Color2.xyz * mask.z) * IN.color.xyz;
    float gray = dot(color, float3(0.299f, 0.587f, 0.114f));
    return float4(lerp(gray, color, SaturationFactor), alpha);
}

technique technique0
{
    pass P0
    {
        AlphaBlendEnable = true;
        SrcBlend = SrcAlpha;
        DestBlend = InvSrcAlpha;
        ColorWriteEnable = 7;
        ZEnable = true;
        ZWriteEnable = false;
        CullMode = None;
        VertexShader = compile vs_5_0 vs_main();
        PixelShader = compile ps_5_0 ps_main();
    }
}
