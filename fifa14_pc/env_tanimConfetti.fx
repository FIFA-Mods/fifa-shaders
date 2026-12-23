// env_tanimConfetti.fx
// build: fxc /T fx_2_0 /Op /Gec (9.29.952.3111) - output is byte-identical to the FIFA 14 .fxo

float4 PixelOutputConstants : confetti_volume;
float ballExposureModifier : confetti_volume = 1.0f;
float auto_exposure_sky : confetti_volume = 1.0f;
float4 EyePt : EyePt;
float4x4 ViewProjection : ViewProjection;
float4x4 World : World;
float Time : global;
float TimeFactor : confetti_volume;
float4 Color0 : confetti_volume;
float4 Color1 : confetti_volume;
float4 Color2 : confetti_volume;
float2 Tiling : confetti_volume;
float DeltaUVFactor : confetti_volume;
float DeltaUVFactor2 : confetti_volume;
float ScaleFactor : confetti_volume;
float SaturationFactor : confetti_volume;

texture diffuse_texture_confetti : textures < string scope = "material"; >;
sampler2D diffuseSampler : textures < string Texture = "diffuse_texture_confetti"; > = sampler_state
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
    Texture = <diffuse_texture_confetti>;
};

texture normal_texture_confetti : textures < string scope = "material"; >;
sampler2D normalSampler : textures < string Texture = "normal_texture_confetti"; > = sampler_state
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
    Texture = <normal_texture_confetti>;
};

texture alpha_texture_confetti : textures < string scope = "material"; >;
sampler2D alphaSampler : textures < string Texture = "alpha_texture_confetti"; > = sampler_state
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
    Texture = <alpha_texture_confetti>;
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
    float4 uv         : TEXCOORD0; // xy = fixed, zw = tiled and scrolled
    float facing     : TEXCOORD1; // cosine between normal and view direction
};

VS_OUTPUT vs_main(VS_INPUT IN)
{
    VS_OUTPUT OUT;
    float3 pos = IN.position.xyz * ScaleFactor;
    OUT.position = mul(float4(pos, 1.0f), ViewProjection);
    OUT.color = IN.color;
    OUT.uv.xy = IN.uv.xy;
    OUT.uv.zw = IN.uv.xy * Tiling + float2(0.0f, Time * TimeFactor);
    OUT.facing = dot(normalize(EyePt.xyz - pos), IN.normal.xyz);
    return OUT;
}

float4 ps_main(VS_OUTPUT IN) : COLOR
{
    // the texture channels are the masks of the three confetti colours
    float2 offset = tex2D(normalSampler, IN.uv.xy).xy * DeltaUVFactor;
    float3 mask = tex2D(diffuseSampler, offset + IN.uv.zw).xyz;
    float coverage = mask.x + mask.y + mask.z;
    mask = saturate(mask * 10.0f);
    float alpha = coverage * IN.color.w * tex2D(alphaSampler, IN.uv.xy).x * IN.facing;

    float3 color = (Color0.xyz * mask.x + Color1.xyz * mask.y + Color2.xyz * mask.z) * IN.color.xyz;
    float gray = dot(color, float3(0.299f, 0.587f, 0.114f));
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
