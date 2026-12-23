// wipe_recolor.fx
// build: fxc /T fx_2_0 /Op /Gec (9.29.952.3111) - output is byte-identical to the FIFA 14 .fxo

#define DEFAULT_SAMPLER_STATES BorderColor = 0; MipMapLodBias = 0; MaxMipLevel = 0; MaxAnisotropy = 1;

float4 envLgt_param_0 : global = { 5e+01f, 0.0065f, 0.0001f, 1.136f };
float4 envLgt_param_1 : global = { 0.0f, 0.036f, -3.0f, 155.8f };
float4 keyLgt_param_0 : global = { -1.0f, 1.0f, 0.0f, 0.0f };
float4 keyLgt_param_1 : global = { 1.0f, 1.0f, 1.0f, 1.156f };
float4 keyLgt_param_2 : global = { 1.0f, 1.0f, 1.0f, 1.0f };
float4 keyLgt_param_3 : global = { 0.039f, 1.212f, 0.0f, 39.61f };
float4 mtl_param_0 : global = { 0.82f, 0.38294f, 0.38294f, 0.0f };
float4 mtl_param_1 : global = { 1.247f, 0.4416f, 0.0f, 0.0f };
float4 mtl_param_2 : global = { 46.36f, 0.2727f, 1.0f, 1.0f };
float4 EyePt : EyePt;

texture diffuseTexture : textures < string scope = "material"; >;
sampler2D diffuseTextureSampler : textures < string Texture = "diffuseTexture"; > = sampler_state
{
    DEFAULT_SAMPLER_STATES
    Texture = <diffuseTexture>;
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = Linear;
    AddressU = Wrap;
    AddressV = Wrap;
};

texture normalMap : textures < string scope = "material"; >;
sampler2D normalMapSampler : textures < string Texture = "normalMap"; > = sampler_state
{
    DEFAULT_SAMPLER_STATES
    Texture = <normalMap>;
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = Linear;
    AddressU = Wrap;
    AddressV = Wrap;
};

texture coeffMap : textures < string scope = "material"; >;
sampler2D coeffMapSampler : textures < string Texture = "coeffMap"; > = sampler_state
{
    DEFAULT_SAMPLER_STATES
    Texture = <coeffMap>;
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = Linear;
    AddressU = Wrap;
    AddressV = Wrap;
};

texture envDiffuseTexture : textures < string scope = "material"; string paramblock = "envDiffuseTexture"; >;
samplerCUBE envDiffuseTextureSampler : textures < string Texture = "envDiffuseTexture"; > = sampler_state
{
    DEFAULT_SAMPLER_STATES
    Texture = <envDiffuseTexture>;
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = Linear;
    AddressU = Clamp;
    AddressV = Clamp;
    AddressW = Clamp;
};

texture envSpecTexture : textures < string scope = "material"; string paramblock = "envSpecTexture"; >;
samplerCUBE envSpecTextureSampler : textures < string Texture = "envSpecTexture"; > = sampler_state
{
    DEFAULT_SAMPLER_STATES
    Texture = <envSpecTexture>;
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = Linear;
    AddressU = Clamp;
    AddressV = Clamp;
    AddressW = Clamp;
};

float4 PixelOutputConstants : global;
float4x4 ViewInverse : ViewInverse;
float4x4 World : World;
float4x4 WorldViewProjection : WorldViewProjection;
float4 MaterialColour : global;

struct VS_INPUT
{
    float4 position : POSITION;
    float4 uv : TEXCOORD0;
    float4 color : COLOR0;
};

struct VS_OUTPUT
{
    float4 position : POSITION;
    float4 color : COLOR0;
    float2 uv : TEXCOORD0;
};

VS_OUTPUT vs_main(VS_INPUT IN)
{
    VS_OUTPUT OUT;
    OUT.position = mul(float4(IN.position.xyz, 1.0f), WorldViewProjection);
    OUT.color = IN.color;
    OUT.uv = IN.uv.xy;
    return OUT;
}

float4 ps_main(VS_OUTPUT IN) : COLOR
{
    float4 base = tex2D(diffuseTextureSampler, IN.uv) * IN.color;

    // overlay blend with MaterialColour
    float3 color = base.xyz >= 0.5f ? 1.0f - 2.0f * (1.0f - base.xyz) * (1.0f - MaterialColour.xyz) : 2.0f * (base.xyz * MaterialColour.xyz);
    return float4(color * mtl_param_1.x * mtl_param_2.z, base.w);
}

technique basic
{
    pass P0
    {
        ColorWriteEnable = 7;
        CullMode = CW;
        AlphaBlendEnable = false;
        AlphaTestEnable = false;
        ZEnable = true;
        ZWriteEnable = true;
        ZFunc = LessEqual;
        VertexShader = compile vs_3_0 vs_main();
        PixelShader = compile ps_3_0 ps_main();
    }
}
