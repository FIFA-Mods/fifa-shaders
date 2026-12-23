// goalbase.fx
// build: fxc /T fx_2_0 /Op /Gec (9.29.952.3111) - output is byte-identical to the FIFA 14 .fxo

#define DEFAULT_SAMPLER_STATES BorderColor = 0; MipMapLodBias = 0; MaxMipLevel = 0; MaxAnisotropy = 1;

float4 env_mtl_specularColor : global = { 1.0f, 1.0f, 1.0f, 1.0f };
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

float4 env_lgt1_position : global = { 0.0f, 1e+03f, 0.0f, 1.0f };
float4 env_lgt1_colorI : global = { 1.0f, 1.0f, 1.0f, 0.33f };
float4 env_lgt2_position : global = { 1e+03f, 0.0f, 0.0f, 1.0f };
float4 env_lgt2_colorI : global = { 1.0f, 1.0f, 1.0f, 0.33f };
float4 PixelOutputConstants : global;
float ballExposureModifier : global = 1.0f;
float auto_exposure_sky : global = 1.0f;
float4 coveragemap_param_0 : global = { 0.0f, 1.0f, 0.0f, 0.0f };
float4 coveragemap_param_1 : global = { 1.0f, 1.0f, 0.0f, 0.0f };

texture coverageMap : textures < string scope = "material"; >;
sampler2D coverageMapSampler : textures < string Texture = "coverageMap"; > = sampler_state
{
    DEFAULT_SAMPLER_STATES
    Texture = <coverageMap>;
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = None;
    AddressU = Clamp;
    AddressV = Clamp;
};

float4x4 World : World;
float4x4 WorldViewProjection : WorldViewProjection;
float4 EyePt : EyePt;
float4 simplelgt1_color : global = { 0.0f, 0.0f, 0.0f, 1.0f };
float4 simplelgt_ambient_color : global = { 0.0f, 0.0f, 0.0f, 1.0f };
float simplelgt_covmap_contrib : global = 4.0f;

struct VS_INPUT
{
    float4 position : POSITION;
    float4 normal : NORMAL;
    float4 uv : TEXCOORD0;
};

struct VS_OUTPUT
{
    float4 position : POSITION;
    float2 uv : TEXCOORD0;
    float4 localPos : TEXCOORD1; // position without the translation of World
    float3 view : TEXCOORD2;
    float3 normal : TEXCOORD3;
    float4 worldPos : TEXCOORD8;
};

VS_OUTPUT vs_main(VS_INPUT IN)
{
    VS_OUTPUT OUT;
    OUT.position = mul(float4(IN.position.xyz, 1.0f), WorldViewProjection);
    OUT.worldPos = mul(float4(IN.position.xyz, 1.0f), World);
    OUT.localPos = mul(IN.position.xyz, (float3x4)World);
    OUT.normal = normalize(mul(IN.normal.xyz, (float3x3)World));
    OUT.view = normalize(EyePt.xyz - OUT.localPos.xyz);
    OUT.uv = IN.uv.xy;
    return OUT;
}

// coverage map: light level on the pitch, the position is projected to the ground along coveragemap_param_0
float coverage(float3 worldPos)
{
    float2 pos = worldPos.zx * float2(-1.0f, 1.0f) + (-worldPos.y / coveragemap_param_0.y) * coveragemap_param_0.zx;
    return pow(tex2D(coverageMapSampler, pos * (1.0f / 14000.0f) + 0.5f).x, coveragemap_param_1.x);
}

float4 ps_main(VS_OUTPUT IN) : COLOR
{
    float cov = coverage(IN.worldPos.xyz);

    // one light, faded with the coverage, on top of the ambient colour (w = intensity)
    float3 L = normalize(env_lgt1_position.xyz - IN.localPos.xyz);
    float light = saturate(dot(L, IN.normal)) * pow(cov, simplelgt_covmap_contrib);
    float3 key = simplelgt1_color.xyz * simplelgt1_color.w;
    float3 ambient = simplelgt_ambient_color.xyz * simplelgt_ambient_color.w;
    float3 diffuse = light * key + (1.0f - light) * ambient;

    float4 base = tex2D(diffuseTextureSampler, IN.uv);
    base.xyz *= base.xyz;

    // blend between the transparent and the opaque look with the texture alpha
    float opacity = base.w * env_mtl_surfaceCoeff.x;
    float4 result;
    result.w = opacity;
    float3 color = lerp(env_mtl_transmitColor.xyz * env_mtl_highLightCoeff.y, base.xyz * diffuse, opacity);
    result.xyz = sqrt(color * cov * PixelOutputConstants.x * auto_exposure_sky);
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
