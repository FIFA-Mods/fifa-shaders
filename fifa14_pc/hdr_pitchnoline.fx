// hdr_pitchnoline.fx
// build: fxc /T fx_2_0 /Op /Gec (9.29.952.3111) - output is byte-identical to the FIFA 14 .fxo

#define DEFAULT_SAMPLER_STATES BorderColor = 0; MipMapLodBias = 0; MaxMipLevel = 0; MaxAnisotropy = 1;

float4x4 ViewProjection : ViewProjection;
float4 EyePt : EyePt;
float4 camera_info;
float4 pitch_grassColor : global = { 1.0f, 1.0f, 0.0f, 1.0f };
float4 pitch_grassColor2 : global = { 1.0f, 0.0f, 0.0f, 1.0f };
float4 pitch_desaturateFar : global = { 0.5f, 0.25f, 0.0f, 0.0f };
float3 PITCH_BUMP_DIRT_COLOR_TILES : global = { 28.0f, 18.0f, 8.0f };
float pitch_Intensity : global = 3.0f;
float pitch_detailTiling : global = 1.0f;
float4 flatshadow_ambientCorrection : global = { 0.0f, 2.0f, 0.99f, 3e+01f };
float flatshadow_ambientCorrection_use_rgb : global;
float4 pitch_groundColor : global = { 0.134f, 0.067f, 0.0f, 1.0f };
float2 pitch_geom_size : global = { 0.00016452781f, 0.0002586653f };
float2 pitch_size : global = { 0.00019047619f, 0.00029411764f };

texture diffuseTexture : textures < string scope = "material"; >;
sampler2D diffuseTextureSampler : textures < string Texture = "diffuseTexture"; > = sampler_state
{
    DEFAULT_SAMPLER_STATES
    Texture = <diffuseTexture>;
    MinFilter = Anisotropic;
    MagFilter = Linear;
    MaxAnisotropy = 8;
    MipMapLodBias = 0.0f;
    MipFilter = Linear;
    AddressU = Wrap;
    AddressV = Wrap;
};

texture alphamask : textures < string scope = "material"; >;
sampler2D alphamaskSampler : textures < string Texture = "alphamask"; > = sampler_state
{
    DEFAULT_SAMPLER_STATES
    Texture = <alphamask>;
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = Linear;
    AddressU = Wrap;
    AddressV = Wrap;
};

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

texture noiseTexture : textures < string scope = "material"; >;
sampler2D noiseTextureSampler : textures < string Texture = "noiseTexture"; > = sampler_state
{
    DEFAULT_SAMPLER_STATES
    Texture = <noiseTexture>;
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = Linear;
    AddressU = Wrap;
    AddressV = Wrap;
};

#define PITCH_DETAIL_ASPECT 1.51194537f

struct VS_INPUT
{
    float4 position : POSITION;
    float4 uv0      : TEXCOORD0;
    float4 uv1      : TEXCOORD1;
};

struct VS_OUTPUT
{
    float4 position  : POSITION;
    float4 uv        : TEXCOORD0; // xy = pitch, zw = light map
    float4 uvDetail  : TEXCOORD1; // xy = tiled grass detail, zw = noise
    float3 screenPos : TEXCOORD3; // xy / z = screen uv
    float4 color1    : COLOR0;
    float4 color2    : COLOR1;
};

struct PS_INPUT
{
    float4 uv        : TEXCOORD0;
    float4 uvDetail  : TEXCOORD1;
    float3 screenPos : TEXCOORD3;
    half4 color1     : COLOR0;
    half4 color2     : COLOR1;
};

float luminance(float3 c)
{
    return dot(c, float3(0.299f, 0.587f, 0.114f));
}

VS_OUTPUT vs_main(VS_INPUT IN)
{
    VS_OUTPUT OUT;
    OUT.position = mul(float4(IN.position.xyz, 1.0f), ViewProjection);
    OUT.uv.xy = IN.uv0.xy;
    OUT.uv.zw = IN.uv1.xy;
    OUT.uvDetail.xy = IN.uv0.xy * float2(1.0f, PITCH_BUMP_DIRT_COLOR_TILES.z) * float2(PITCH_BUMP_DIRT_COLOR_TILES.z, pitch_detailTiling) * float2(pitch_detailTiling, PITCH_DETAIL_ASPECT);
    OUT.uvDetail.zw = IN.uv0.xy * 2.0f;

    OUT.screenPos = float3(OUT.position.x, -OUT.position.y, OUT.position.w) + OUT.position.w;

    float dist = saturate((length(EyePt.xyz - IN.position.xyz) - camera_info.x) * 0.0001f);
    float desat = pow(dist, pitch_desaturateFar.y) * pitch_desaturateFar.x;
    float bright = pow(dist, pitch_desaturateFar.w) * pitch_desaturateFar.z + 1.0f;
    OUT.color1.xyz = lerp(pitch_grassColor.xyz, luminance(pitch_grassColor.xyz), desat) * bright;
    OUT.color1.w = pitch_grassColor.w;
    OUT.color2.xyz = lerp(pitch_grassColor2.xyz, luminance(pitch_grassColor2.xyz), desat) * bright;
    OUT.color2.w = pitch_grassColor2.w;
    return OUT;
}

float4 ps_main(PS_INPUT IN) : COLOR
{
    float3 color = lerp(IN.color2.xyz, IN.color1.xyz, IN.color2.w);

    // ground colour shows through where the grass detail is dark
    float4 detail = tex2D(diffuseTextureSampler, IN.uvDetail.xy);
    float ground = 1.0f - detail.y;
    color = detail.y * color + pitch_groundColor.xyz * (ground * ground);

    color *= tex2D(noiseTextureSampler, IN.uvDetail.zw).x;
    color *= pitch_Intensity;

    // flat shadow map, sampled in screen space (3 taps): 1 = fully in shadow
    float2 suv = lerp(shadowUVViewport.xy, shadowUVViewport.zw, IN.screenPos.xy / IN.screenPos.z);
    float s = tex2D(PitchFlatShadowSampler, suv).x;
    s += tex2D(PitchFlatShadowSampler, suv + float2(-1.0f / 1280.0f, 0.0f)).x;
    s += tex2D(PitchFlatShadowSampler, suv + float2(1.0f / 1280.0f, 1.0f / 720.0f)).x;
    float shadow = 1.0f - (1.0f - s / 3.0f);

    // light map: RGB * (A * 2) with the dynamic encoding, RGB / A otherwise
    float4 lightmap = tex2D(ambientDynamicTextureSampler, IN.uv.zw);
    float scale = lgtMap_useDynamicEncoding > 0.0f ? lightmap.w * 2.0f : 1.0f / lightmap.w;
    float3 light = lightmap.xyz * scale;

    // shadow strength depends on the light map level
    float amb = lerp(lightmap.w, 1.0f - light.y, flatshadow_ambientCorrection_use_rgb);
    amb = saturate((amb - flatshadow_ambientCorrection.y) / (flatshadow_ambientCorrection.x - flatshadow_ambientCorrection.y));
    float dark = saturate(shadow - flatshadow_ambientCorrection.z) * flatshadow_ambientCorrection.w;
    light *= 1.0f - shadow * amb - dark * (1.0f - amb);

    return float4(light * color * PixelOutputConstants.x, 0.0f);
}

technique pitch_singleshadow
{
    pass P0
    {
        ColorWriteEnable = 7;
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
technique pitch_multishadow
{
    pass P0
    {
        ColorWriteEnable = 7;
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
