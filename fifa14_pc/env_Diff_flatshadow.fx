// env_Diff_flatshadow.fx
// build: fxc /T fx_2_0 /Op /Gec (9.29.952.3111) - output is byte-identical to the FIFA 14 .fxo

#define DEFAULT_SAMPLER_STATES BorderColor = 0; MipMapLodBias = 0; MaxMipLevel = 0; MaxAnisotropy = 1;

float4 env_mtl_highLightCoeff : global = { 2.8f, 0.0f, 99.0f, 0.3f };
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
float ballExposureModifier : global = 1.0f;
float auto_exposure_sky : global = 1.0f;
float4 shadowUVViewport : global;

texture PitchFlatShadow : textures < string scope = "material"; >;
sampler2D PitchFlatShadowSampler : textures < string Texture = "PitchFlatShadow"; > = sampler_state
{
    DEFAULT_SAMPLER_STATES
    Texture = <PitchFlatShadow>;
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = None;
    AddressU = Border;
    AddressV = Border;
    BorderColor = float4(0.0f, 0.0f, 0.0f, 0.0f);
};

float4x4 World : World;
float4x4 WorldViewProjection : WorldViewProjection;
float4x4 ViewProjection : ViewProjection;
float4 flatshadow_ambientCorrection : global = { 0.0f, 2.0f, 0.99f, 3e+01f };
float flatshadow_ambientCorrection_use_rgb : global;

struct VS_INPUT
{
    float4 position : POSITION;
    float4 uv0      : TEXCOORD0;
    float4 uv1      : TEXCOORD1;
};

struct VS_OUTPUT
{
    float4 position   : POSITION;
    float2 uv         : TEXCOORD0;
    float2 uvLightmap : TEXCOORD6;
    float3 screenPos  : TEXCOORD7; // xy / z = screen uv
};

VS_OUTPUT vs_main(VS_INPUT IN)
{
    VS_OUTPUT OUT;
    OUT.position = mul(float4(IN.position.xyz, 1.0f), WorldViewProjection);
    // position on the ground (y = 0) in screen space
    float4 worldPos = mul(float4(IN.position.xyz, 1.0f), World);
    worldPos.y = 0.0f;
    float4 screenPos = mul(worldPos, ViewProjection);
    OUT.screenPos = float3(screenPos.x, -screenPos.y, screenPos.w) + screenPos.w;
    OUT.uv = IN.uv0.xy;
    OUT.uvLightmap = IN.uv1.xy;
    return OUT;
}

float4 ps_main(VS_OUTPUT IN) : COLOR
{
    // flat shadow map, sampled in screen space (3 taps): 1 = fully in shadow
    float2 suv = lerp(shadowUVViewport.xy, shadowUVViewport.zw, IN.screenPos.xy / IN.screenPos.z);
    float s = tex2D(PitchFlatShadowSampler, suv).x;
    s += tex2D(PitchFlatShadowSampler, suv + float2(-1.0f / 1280.0f, 0.0f)).x;
    s += tex2D(PitchFlatShadowSampler, suv + float2(1.0f / 1280.0f, 1.0f / 720.0f)).x;
    float shadow = 1.0f - (1.0f - s / 3.0f);

    // light map: RGB * (A * 2) with the dynamic encoding, RGB / A otherwise; gamma 2.0
    float4 lightmap = tex2D(ambientDynamicTextureSampler, IN.uvLightmap);
    float3 light = lightmap.xyz * (lgtMap_useDynamicEncoding > 0.0f ? lightmap.w * 2.0f : 1.0f / lightmap.w);
    light *= light;

    // shadow strength depends on the light map level
    float amb = lerp(lightmap.w, 1.0f - light.y, flatshadow_ambientCorrection_use_rgb);
    amb = saturate((amb - flatshadow_ambientCorrection.y) / (flatshadow_ambientCorrection.x - flatshadow_ambientCorrection.y));
    float dark = saturate(shadow - flatshadow_ambientCorrection.z) * flatshadow_ambientCorrection.w;
    light *= 1.0f - shadow * amb - dark * (1.0f - amb);

    float4 base = tex2D(diffuseTextureSampler, IN.uv);
    base.xyz *= base.xyz;
    return float4(sqrt(light * base.xyz * PixelOutputConstants.x * auto_exposure_sky.x), base.w);
}

technique textured
{
    pass P0
    {
        ColorWriteEnable = 7;
        CullMode = CW;
        SrcBlend = SrcAlpha;
        DestBlend = InvSrcAlpha;
        AlphaBlendEnable = true;
        AlphaTestEnable = true;
        AlphaRef = 16;
        AlphaFunc = Greater;
        ZEnable = true;
        ZWriteEnable = true;
        ZFunc = LessEqual;
        VertexShader = compile vs_3_0 vs_main();
        PixelShader = compile ps_3_0 ps_main();
    }
}
