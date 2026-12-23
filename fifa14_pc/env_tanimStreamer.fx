// env_tanimStreamer.fx
// build: fxc /T fx_2_0 /Op /Gec (9.29.952.3111) - output is byte-identical to the FIFA 14 .fxo

float4 PixelOutputConstants : streamers_volume;
float ballExposureModifier : streamers_volume = 1.0f;
float auto_exposure_sky : streamers_volume = 1.0f;
float4 EyePt : EyePt;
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

texture diffuse_texture_streamers : textures < string scope = "material"; >;
sampler2D colorSampler : textures < string Texture = "diffuse_texture_streamers"; > = sampler_state
{
    AddressU = Wrap;
    AddressV = Wrap;
    BorderColor = 0;
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = Linear;
    MipMapLodBias = 0.0f;
    MaxMipLevel = 0;
    MaxAnisotropy = 1;
    Texture = <diffuse_texture_streamers>;
};

texture normal_texture_streamers : textures < string scope = "material"; >;
sampler2D wiggleSampler : textures < string Texture = "normal_texture_streamers"; > = sampler_state
{
    AddressU = Wrap;
    AddressV = Wrap;
    BorderColor = 0;
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = Linear;
    MipMapLodBias = 0.0f;
    MaxMipLevel = 0;
    MaxAnisotropy = 1;
    Texture = <normal_texture_streamers>;
};

texture alpha_texture_streamers : textures < string scope = "material"; >;
sampler2D alphaSampler : textures < string Texture = "alpha_texture_streamers"; > = sampler_state
{
    AddressU = Wrap;
    AddressV = Wrap;
    BorderColor = 0;
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = Linear;
    MipMapLodBias = 0.0f;
    MaxMipLevel = 0;
    MaxAnisotropy = 1;
    Texture = <alpha_texture_streamers>;
};

struct VS_INPUT
{
    float4 position : POSITION;
    float4 normal   : NORMAL;
    float4 color    : COLOR0;
    float4 uv       : TEXCOORD0;
};

struct VS_OUTPUT
{
    float4 position   : POSITION;
    float4 color      : COLOR0;
    float4 uv         : TEXCOORD0;
    float facing     : TEXCOORD1; // cosine between normal and view direction
};

VS_OUTPUT vs_main(VS_INPUT IN)
{
    VS_OUTPUT OUT;
    // wave sideways to the horizontal direction of the normal; WaveParams: x = speed, y = amplitude
    float3 side = normalize(cross(normalize(float3(IN.normal.x, 0.0f, IN.normal.z)), float3(0.0f, 1.0f, 0.0f)));
    float wave = sin(Time * WaveParams.x + (cos(IN.position.y) + cos(IN.position.x)));
    float3 pos = IN.position.xyz * ScaleFactor + wave * side * WaveParams.y;
    OUT.position = mul(float4(pos, 1.0f), ViewProjection);
    OUT.color = IN.color;
    OUT.uv = IN.uv;
    OUT.facing = dot(normalize(EyePt.xyz - pos), IN.normal.xyz);
    return OUT;
}

float4 ps_main(VS_OUTPUT IN) : COLOR
{
    float time = Time * TimeFactor;
    float2 wiggle = tex2D(wiggleSampler, IN.uv.xy * Tiling + float2(0.0f, frac(time * WiggleTimeFactor))).xy * 2.0f - 1.0f;
    float2 uv = IN.uv.xy * Tiling + float2(0.0f, frac(time * ColorTimeFactor) * 2.0f - 1.0f) + wiggle * WiggleUVFactor;

    // the texture channels are the masks of the three streamer colours
    float3 mask = tex2Dbias(colorSampler, float4(uv, 0.0f, -2.0f)).xyz;
    float coverage = max(mask.x, max(mask.y, mask.z));
    mask = saturate(mask * 10.0f);
    float alpha = coverage * (tex2D(alphaSampler, IN.uv.xy).x * IN.color.w * IN.facing);

    float3 color = (Color0.xyz * mask.x + Color1.xyz * mask.y + Color2.xyz * mask.z) * IN.color.xyz;
    half gray = dot(color, float3(0.299f, 0.587f, 0.114f));
    return float4(lerp(gray, color, SaturationFactor), alpha);
}

technique technique0
{
    pass P0
    {
        ColorWriteEnable = 7;
        CullMode = None;
        SrcBlend = SrcAlpha;
        DestBlend = InvSrcAlpha;
        AlphaBlendEnable = true;
        AlphaTestEnable = true;
        AlphaRef = 16;
        AlphaFunc = Greater;
        ZEnable = true;
        ZWriteEnable = false;
        ZFunc = LessEqual;
        VertexShader = compile vs_3_0 vs_main();
        PixelShader = compile ps_3_0 ps_main();
    }
}
