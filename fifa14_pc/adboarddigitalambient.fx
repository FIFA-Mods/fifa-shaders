// adboarddigitalambient.fx
// build: fxc /T fx_2_0 /Op /Gec (9.29.952.3111) - output is byte-identical to the FIFA 14 .fxo

#define DEFAULT_SAMPLER_STATES BorderColor = 0; MipMapLodBias = 0; MaxMipLevel = 0; MaxAnisotropy = 1;

float4 env_mix_aux : global = { 0.5f, 2.2f, 0.0f, 0.1f };

texture diffuseTexture : textures < string scope = "material"; >;
sampler2D diffuseTextureSampler : textures < string Texture = "diffuseTexture"; > = sampler_state
{
    DEFAULT_SAMPLER_STATES
    Texture = <diffuseTexture>;
    MinFilter = Anisotropic;
    MaxAnisotropy = 4;
    MagFilter = Linear;
    MipFilter = Linear;
    AddressU = Wrap;
    AddressV = Wrap;
};

float4 lgtmap_param_1 : global = { 1.0f, 1.0f, 1.0f, 1.0f };
float4 lgtMap_shadowColour : global = { 1.0f, 1.0f, 1.0f, 1.0f };
float4 lgtMap_highlightColour : global = { 1.0f, 1.0f, 1.0f, 1.0f };
float4 lgtMap_blendParams : global = { 0.2f, 1.0f, 1.0f, 1.0f };
float2 lgtMap_colourParams : global = { 0.5f, 0.0f };
float lgtMap_useDynamicEncoding : global = 1.0f;

texture ambientTexture : textures < string scope = "material"; >;
sampler2D ambientTextureSampler : textures < string Texture = "ambientTexture"; > = sampler_state
{
    DEFAULT_SAMPLER_STATES
    Texture = <ambientTexture>;
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = Linear;
    AddressU = Wrap;
    AddressV = Wrap;
};

texture ambientDynamicTexture : textures < string scope = "material"; >;
sampler2D ambientDynamicTextureSampler : textures < string Texture = "ambientDynamicTexture"; > = sampler_state
{
    DEFAULT_SAMPLER_STATES
    Texture = <ambientDynamicTexture>;
    MinFilter = Anisotropic;
    MagFilter = Linear;
    MipFilter = Linear;
    AddressU = Wrap;
    AddressV = Wrap;
    MaxAnisotropy = 2;
};

float4 PixelOutputConstants : global;

texture incandescenceMap : textures < string scope = "material"; >;
sampler2D incandescenceMapSampler : textures < string Texture = "incandescenceMap"; > = sampler_state
{
    DEFAULT_SAMPLER_STATES
    Texture = <incandescenceMap>;
    MinFilter = Anisotropic;
    MagFilter = Linear;
    MipFilter = Linear;
    AddressU = Wrap;
    AddressV = Wrap;
    MaxAnisotropy = 8;
};

float4x4 World : World;
float4x4 WorldViewProjection : WorldViewProjection;
float4 adboard_scroll : global;
float2 adboard_fade : global = { 1.0f, 1.0f };
float3 adboard_ledintensity : global = { 1.0f, 0.5f, 0.05f };
float adboard_numrows : global = 16.0f;

struct VS_INPUT
{
    float4 position : POSITION;
    float4 uv0      : TEXCOORD0;
    float4 uv1      : TEXCOORD1;
};

struct VS_OUTPUT
{
    float4 position   : POSITION;
    float4 uv         : TEXCOORD0; // xy = scrolled, zw = LED pattern
    float2 uvLightmap : TEXCOORD6;
};

VS_OUTPUT vs_main(VS_INPUT IN)
{
    VS_OUTPUT OUT;
    OUT.position = mul(float4(IN.position.xyz, 1.0f), WorldViewProjection);
    OUT.uv.zw = float2(IN.uv0.x, IN.uv0.y * adboard_numrows) * float2(32.0f, 8.0f);
    OUT.uv.xy = IN.uv0.xy + adboard_scroll.zw;
    OUT.uvLightmap = IN.uv1.xy;
    return OUT;
}

float4 ps_main(VS_OUTPUT IN) : COLOR
{
    // light map: RGB * (A * 2) with the dynamic encoding, RGB / A otherwise; gamma 2.0
    float4 lightmap = tex2D(ambientDynamicTextureSampler, IN.uvLightmap);
    float3 light = lightmap.xyz * (lgtMap_useDynamicEncoding > 0.0f ? lightmap.w * 2.0f : 1.0f / lightmap.w);
    light *= light;

    float3 color = tex2D(diffuseTextureSampler, IN.uv.xy).xyz;
    color = color * color * adboard_fade.x * adboard_fade.y;

    // adboard_ledintensity: x = picture, y = light map, z = LED pattern that is always visible
    float3 led = tex2D(incandescenceMapSampler, IN.uv.zw).xyz;
    color = color * (led * adboard_ledintensity.x) * (light * adboard_ledintensity.y + led) + led * adboard_ledintensity.z;
    color *= color;
    return float4(sqrt(color * PixelOutputConstants.x), 1.0f);
}

technique textured
{
    pass P0
    {
        ColorWriteEnable = 15;
        CullMode = CW;
        AlphaTestEnable = false;
        AlphaBlendEnable = false;
        ZEnable = true;
        ZWriteEnable = true;
        ZFunc = LessEqual;
        VertexShader = compile vs_3_0 vs_main();
        PixelShader = compile ps_3_0 ps_main();
    }
}
