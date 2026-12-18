// ball.fx
// build: fxc /T fx_2_0 /Op /Gec (9.29.952.3111) - output is byte-identical to the FIFA 14 .fxo

#define DEFAULT_SAMPLER_STATES BorderColor = 0; MipMapLodBias = 0; MaxMipLevel = 0; MaxAnisotropy = 1;

float4 coveragemap_param_0 : global = { 0.0f, 1.0f, 0.0f, 0.0f };
float4 coveragemap_param_1 : global = { 1.0f, 1.0f, 0.0f, 0.0f };
float4 envLgt_param_0 : global = { 50.0f, 0.0065f, 0.0001f, 1.136f };
float4 envLgt_param_1 : global = { 0.0f, 0.036f, -3.0f, 155.8f };
float4 keyLgt_param_0 : global = { -1.0f, 1.0f, 0.0f, 0.0f };
float4 keyLgt_param_1 : global = { 1.0f, 1.0f, 1.0f, 1.156f };
float4 keyLgt_param_2 : global = { 1.0f, 1.0f, 1.0f, 1.0f };
float4 keyLgt_param_3 : global = { 0.039f, 1.212f, 0.0f, 39.61f };
float4 mtl_param_0 : global = { 0.82f, 0.38294f, 0.38294f, 0.0f };
float4 mtl_param_1 : global = { 1.247f, 0.4416f, 0.0f, 0.0f };
float4 mtl_param_2 : global = { 46.36f, 0.2727f, 1.0f, 1.0f };
float4 shadow_param_0 : global = { 1.0f, 0.017f, 0.0f, 0.0f };
float4 EyePt : EyePt;
float ballExposureModifier : global = 1.0f;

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

texture shadowMap : textures < string scope = "material"; >;
sampler2D shadowMapSampler : textures < string Texture = "shadowMap"; > = sampler_state
{
    DEFAULT_SAMPLER_STATES
    Texture = <shadowMap>;
    MinFilter = Point;
    MagFilter = Point;
    MipFilter = None;
    AddressU = Clamp;
    AddressV = Clamp;
};

int selfShadowEnable : global = 1;
float4 offsetsize : global = { 0.0f, 0.0f, 1.0f, 1.0f };
float4 PixelOutputConstants : global;

float4x4 ViewInverse : ViewInverse;
float4x4 World : World;
float4x4 WorldViewProjection : WorldViewProjection;
float4x4 LightViewProj1 : LightViewProj1;

struct VS_INPUT
{
    float4 position : POSITION;
    float4 normal   : NORMAL;
    float4 tangent  : TANGENT;
    float4 uv       : TEXCOORD0;
};

struct VS_OUTPUT
{
    float4 position  : POSITION;
    float3 normal    : TEXCOORD0;
    float3 view      : TEXCOORD1;
    float4 worldPos  : TEXCOORD2;
    float2 uv        : TEXCOORD3;
    float3 tangent   : TEXCOORD4;
    float3 binormal  : TEXCOORD5;
    float4 shadowPos : TEXCOORD6;
};

VS_OUTPUT vs_main(VS_INPUT IN)
{
    VS_OUTPUT OUT;
    OUT.position = mul(IN.position, WorldViewProjection);
    OUT.worldPos = mul(IN.position, World);
    OUT.view = normalize(EyePt.xyz - OUT.worldPos.xyz);
    OUT.normal = mul(IN.normal.xyz, (float3x3)World);
    OUT.tangent = mul(IN.tangent.xyz, (float3x3)World);
    OUT.binormal = cross(OUT.normal, OUT.tangent);
    OUT.uv = IN.uv.xy;
    OUT.shadowPos = mul(float4(OUT.worldPos.xyz, 1.0f), LightViewProj1);
    OUT.shadowPos.xy = OUT.shadowPos.xy * float2(0.5f, -0.5f) + 0.5f;
    OUT.shadowPos.xy = OUT.shadowPos.xy * offsetsize.zw + offsetsize.xy;
    OUT.shadowPos.w = 1.0f;
    return OUT;
}

#define SHADOWMAP_SIZE 1024.0f
#define PITCH_COVERAGE_SIZE 14000.0f

// shadow test for one row of 4 shadow map texels: 1 = in shadow, 0 = lit
float4 shadow_row(float3 pos, float y)
{
    float4 s;
    s.x = tex2D(shadowMapSampler, pos.xy + float2(-1.5f, y) / SHADOWMAP_SIZE).x;
    s.y = tex2D(shadowMapSampler, pos.xy + float2(-0.5f, y) / SHADOWMAP_SIZE).x;
    s.z = tex2D(shadowMapSampler, pos.xy + float2( 0.5f, y) / SHADOWMAP_SIZE).x;
    s.w = tex2D(shadowMapSampler, pos.xy + float2( 1.5f, y) / SHADOWMAP_SIZE).x;
    return ceil(pos.z - s);
}

// 8 bilinear PCF taps in a ring around the pixel (3x3 without the centre), folded into 4x4 point samples
float shadow_pcf(float3 pos, float scale)
{
    float2 f = frac(pos.xy * SHADOWMAP_SIZE + 0.5f);
    float2 g = 1.0f - f;
    float4 w = float4(f.y * g.x, g.x * g.y, f.x * g.y, f.x * f.y);
    float4 edge = w.yywz + w.xzxw;
    float4 inner = float4(1.0f, 1.0f, 1.0f, 1.0f) - w.yzxw;
    float4 rows;
    rows.x = dot(shadow_row(pos, -1.5f), float4(w.y, edge.y, edge.y, w.z));
    rows.y = dot(shadow_row(pos, -0.5f), float4(edge.x, inner.x, inner.y, edge.w));
    rows.z = dot(shadow_row(pos,  0.5f), float4(edge.x, inner.z, inner.w, edge.w));
    rows.w = dot(shadow_row(pos,  1.5f), float4(w.x, edge.z, edge.z, w.w));
    return saturate(1.0f - dot(rows, scale));
}

float luminance(float3 c)
{
    return dot(c, float3(0.299f, 0.587f, 0.114f));
}

float4 ps_main(VS_OUTPUT IN) : COLOR
{
    // normal map: xy = tangent space normal, w = specular mask
    float4 nmap = tex2D(normalMapSampler, IN.uv);
    float3 n;
    n.xy = (nmap.xy * 2.0f - 1.0f) * mtl_param_1.y;
    n.z = 1.0f;
    n = normalize(n);
    float3 N = normalize(mul(n, float3x3(IN.tangent, IN.binormal, IN.normal)));
    float specMask = nmap.w * mtl_param_2.y;

    float3 V = IN.view;
    float3 L = normalize(-keyLgt_param_0.xyz);
    float3 H = normalize(L + V);

    float shadowScale = shadow_param_0.w * 0.125f;

    // stadium shadow: position projected to the ground along the coverage light direction
    float2 covPos = (-IN.worldPos.y / coveragemap_param_0.y) * coveragemap_param_0.zx + IN.worldPos.zx;
    float coverage = pow(tex2D(coverageMapSampler, covPos / PITCH_COVERAGE_SIZE + 0.5f).x, coveragemap_param_1.x);

    float shadow = 1.0f;
    if (selfShadowEnable > 0)
        shadow = shadow_pcf(IN.shadowPos.xyz, shadowScale);

    // x = key light, y = environment
    float2 diff, spec;
    float envExp = mtl_param_2.x * envLgt_param_0.z * 0.05f;

    // key light (keyLgt_param_3: x = diffuse wrap, y = diffuse exponent, w = specular exponent scale)
    float NdotL = dot(normalize(L * keyLgt_param_3.x + N), L);
    float NdotH = saturate(dot(H, N));
    float4 key = lit(NdotL, NdotH, mtl_param_2.x * keyLgt_param_3.w);
    diff.x = pow(key.y, keyLgt_param_3.y) * shadow * coverage;
    spec.x = key.z * shadow * coverage;

    // environment specular (RGB / A encoded cube map)
    float4 envSpec = texCUBE(envSpecTextureSampler, normalize(reflect(-V, N)));
    envSpec.xyz /= envSpec.w;
    float envPow = pow(luminance(envSpec.xyz), envExp);
    float fresnel = lerp(envLgt_param_1.z, 1.0f, 1.0f - abs(dot(N, V)));
    diff.y = 1.0f;
    spec.y = envPow * envLgt_param_0.y * saturate(1.0f - fresnel) + envPow * saturate(fresnel);

    spec *= diff;
    float3 specColor = keyLgt_param_2.xyz * (spec.x * keyLgt_param_2.w) + envSpec.xyz * (spec.y * envLgt_param_0.x);
    specColor *= specMask;

    // environment diffuse (RGB / A encoded cube map); light from below fades out between 1x and 2x envLgt_param_1.w height
    float4 envDiff = texCUBE(envDiffuseTextureSampler, N);
    float3 env = envDiff.xyz / envDiff.w + envLgt_param_1.y;
    env = lerp(env, luminance(env), envLgt_param_1.x);
    env *= 1.0f - saturate(-N.y) * saturate((IN.worldPos.y - envLgt_param_1.w) / envLgt_param_1.w);

    diff *= float2(keyLgt_param_1.w, envLgt_param_0.w);
    float3 diffColor = keyLgt_param_1.xyz * diff.x + env * diff.y;

    // gamma 2.0 albedo plus constant tint
    float3 albedo = tex2D(diffuseTextureSampler, IN.uv).xyz;
    albedo = albedo * albedo + mtl_param_0.xyz * mtl_param_2.w;

    float3 color = diffColor * albedo * mtl_param_1.x + specColor;
    return float4(sqrt(color * mtl_param_2.z), 0.0f);
}

technique basic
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
technique basic_unskinned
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
