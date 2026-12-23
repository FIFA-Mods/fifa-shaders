// env_DiffCoeffCubicEnvBump.fx
// build: fxc /T fx_2_0 /Op /Gec (9.29.952.3111) - output is byte-identical to the FIFA 14 .fxo

#define DEFAULT_SAMPLER_STATES BorderColor = 0; MipMapLodBias = 0; MaxMipLevel = 0; MaxAnisotropy = 1;

float4 env_mtl_colorCoeff : global = { 0.2f, 0.05f, 0.2f, 1.0f };
float4 env_mtl_specularColor : global = { 1.0f, 1.0f, 1.0f, 1.0f };
float4 env_mtl_glowColor : global = { 0.8f, 0.8f, 0.0f, 1.0f };
float4 env_mtl_transmitColor : global = { 0.6f, 0.6f, 1.0f, 1.0f };
float4 env_mtl_surfaceCoeff : global = { 0.5f, 0.0f, 0.0f, 0.0f };
float4 env_mtl_highLightCoeff : global = { 2.8f, 0.0f, 99.0f, 0.3f };
float4 env_mix_aux : global = { 0.5f, 2.2f, 0.0f, 0.1f };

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

texture cubicEnvMap : textures < string scope = "material"; string paramblock = "cubicEnvMap"; >;
samplerCUBE cubicEnvMapSampler : textures < string Texture = "cubicEnvMap"; > = sampler_state
{
    DEFAULT_SAMPLER_STATES
    Texture = <cubicEnvMap>;
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = Linear;
    AddressU = Wrap;
    AddressV = Wrap;
    AddressW = Wrap;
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

float4 env_lgt1_position : global = { 0.0f, 1e+03f, 0.0f, 1.0f };
float4 env_lgt1_colorI : global = { 1.0f, 1.0f, 1.0f, 0.33f };
float4 env_lgt2_position : global = { 1e+03f, 0.0f, 0.0f, 1.0f };
float4 env_lgt2_colorI : global = { 1.0f, 1.0f, 1.0f, 0.33f };
float4 PixelOutputConstants : global;
float ballExposureModifier : global = 1.0f;
float auto_exposure_sky : global = 1.0f;
float4x4 World : World;
float4x4 WorldViewProjection : WorldViewProjection;
float4 EyePt : EyePt;

struct VS_INPUT
{
    float4 position : POSITION;
    float4 normal   : NORMAL;
    float4 tangent  : TANGENT;
    float4 binormal : BINORMAL;
    float4 uv0      : TEXCOORD0;
    float4 uv1      : TEXCOORD1;
};

struct VS_OUTPUT
{
    float4 position   : POSITION;
    float2 uv         : TEXCOORD0;
    float4 worldPos   : TEXCOORD1;
    float3 view       : TEXCOORD2;
    float3 normal     : TEXCOORD3;
    float3 binormal   : TEXCOORD4;
    float3 tangent    : TEXCOORD5;
    float2 uvLightmap : TEXCOORD6;
};

VS_OUTPUT vs_main(VS_INPUT IN)
{
    VS_OUTPUT OUT;
    OUT.position = mul(float4(IN.position.xyz, 1.0f), WorldViewProjection);
    OUT.worldPos = mul(IN.position.xyz, (float3x4)World);
    OUT.normal = normalize(mul(IN.normal.xyz, (float3x3)World));
    OUT.view = normalize(EyePt.xyz - OUT.worldPos.xyz);
    OUT.tangent = normalize(IN.tangent.xyz);
    OUT.binormal = normalize(IN.binormal.xyz);
    OUT.uv = IN.uv0.xy;
    OUT.uvLightmap = IN.uv1.xy;
    return OUT;
}

// Blinn highlight of a point light
float point_specular(float3 lightPos, float3 worldPos, float3 V, float3 N, float power)
{
    float3 H = normalize(normalize(lightPos - worldPos) + V);
    return saturate(pow(saturate(dot(H, N)), power));
}

// reflection of the environment, blurred for low power
float3 sample_reflection(float3 V, float3 N, float power)
{
    return texCUBEbias(cubicEnvMapSampler, float4(reflect(-V, N), (1.0f - saturate(power * 0.01f)) * 9.0f)).xyz;
}

float4 ps_main(VS_OUTPUT IN) : COLOR
{
    float2 n = (tex2D(normalMapSampler, IN.uv).xy - 0.5f) * 2.0f;
    float3 N = normalize((n.x * IN.tangent - n.y * IN.binormal) * env_mtl_highLightCoeff.z + IN.normal);
    float3 V = IN.view;

    // coeffMap: x = specular, y = reflection, z = specular power, w = glow
    float4 coeff = env_mtl_colorCoeff * tex2D(coeffMapSampler, IN.uv);

    float3 env = sample_reflection(V, N, coeff.z);

    // two point lights, colorI: xyz = colour, w = intensity
    float specular = coeff.x * (point_specular(env_lgt1_position.xyz, IN.worldPos.xyz, V, N, coeff.z) * env_mtl_highLightCoeff.x) * env_lgt1_colorI.w;
    specular += coeff.x * (point_specular(env_lgt2_position.xyz, IN.worldPos.xyz, V, N, coeff.z) * env_mtl_highLightCoeff.x) * env_lgt2_colorI.w;
    specular *= 1.0f - coeff.w;
    float3 lightColor = env_lgt1_colorI.xyz * env_lgt1_colorI.w + env_lgt2_colorI.xyz * env_lgt2_colorI.w + env_mtl_specularColor.xyz;

    float4 base = tex2D(diffuseTextureSampler, IN.uv);
    base.xyz *= base.xyz;

    // blend between the transparent and the opaque look with the texture alpha
    float opacity = base.w * env_mtl_surfaceCoeff.x;
    float4 result;
    result.w = opacity + (specular * coeff.y + coeff.y);
    float3 opaque = base.xyz + (env * coeff.y + lightColor * specular);
    float3 transmitted = env_mtl_transmitColor.xyz * env_mtl_highLightCoeff.y + coeff.y * env + specular * lightColor;
    float3 color = lerp(transmitted, opaque, opacity);

    // light map: RGB * (A * 2) with the dynamic encoding, RGB / A otherwise; gamma 2.0
    float4 lightmap = tex2D(ambientDynamicTextureSampler, IN.uvLightmap);
    float3 light = lightmap.xyz * (lgtMap_useDynamicEncoding > 0.0f ? lightmap.w * 2.0f : 1.0f / lightmap.w);
    light = light * light + coeff.w;

    color = color * light + coeff.w * env_mtl_glowColor.xyz;

    // env_mix_aux.x = saturation (0.184 is what the original uses, other effects have 0.114)
    float gray = dot(color, float3(0.299f, 0.587f, 0.184f));
    color = lerp(gray, color, env_mix_aux.x);
    result.xyz = sqrt(color * PixelOutputConstants.x * auto_exposure_sky.x);
    return result;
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
