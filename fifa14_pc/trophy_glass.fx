// trophy_glass.fx
// build: fxc /T fx_2_0 /Op /Gec (9.29.952.3111) - output is byte-identical to the FIFA 14 .fxo

#define DEFAULT_SAMPLER_STATES BorderColor = 0; MipMapLodBias = 0; MaxMipLevel = 0; MaxAnisotropy = 1;

float4 coveragemap_param_0 : global = { 0.0f, 1.0f, 0.0f, 0.0f };
float4 coveragemap_param_1 : global = { 1.0f, 1.0f, 0.0f, 0.0f };
float4 envLgt_param_0 : global = { 5e+01f, 0.0065f, 0.0001f, 1.136f };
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

float4 PixelOutputConstants : global;
float4x4 ViewInverse : ViewInverse;
float4x4 World : World;
float4x4 WorldViewProjection : WorldViewProjection;
float4 overlayColor : global;

// ---------------------------------------------------------------- vertex shader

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
    return OUT;
}

// ---------------------------------------------------------------- lighting

#define PITCH_COVERAGE_SIZE 14000.0f

float luminance(float3 c)
{
    return dot(c, float3(0.299f, 0.587f, 0.114f));
}

// stadium shadow: position projected to the ground along the coverage light direction
float stadium_coverage(float3 worldPos)
{
    float2 pos = (-worldPos.y / coveragemap_param_0.y) * coveragemap_param_0.zx + worldPos.zx;
    return pow(tex2D(coverageMapSampler, pos / PITCH_COVERAGE_SIZE + 0.5f).x, coveragemap_param_1.x);
}

// environment diffuse (RGB / A encoded cube map); light from below fades out between 1x and 2x envLgt_param_1.w height
float3 env_diffuse(float3 N, float height)
{
    float4 envDiff = texCUBE(envDiffuseTextureSampler, N);
    float3 env = envDiff.xyz / envDiff.w + envLgt_param_1.y;
    env = lerp(env, luminance(env), envLgt_param_1.x);
    return env * (1.0f - saturate(-N.y) * saturate((height - envLgt_param_1.w) / envLgt_param_1.w));
}

// tangent space normal map sample to a normalized tangent space normal
float3 unpack_normal(float2 nmap, float scale)
{
    float3 n;
    n.xy = (nmap * 2.0f - 1.0f) * scale;
    n.z = 1.0f;
    return normalize(n);
}

// overlayColor: xyz = colour, w = strength (removes the original colour first)
float3 apply_overlay(float3 color)
{
    color = lerp(color, luminance(color), overlayColor.w);
    return lerp(color, overlayColor.xyz, overlayColor.w * 0.5f);
}

// blurred environment lookup (RGB / A encoded cube map), partly desaturated
float3 sample_environment(float3 dir, float desaturate)
{
    float4 env = texCUBEbias(envSpecTextureSampler, float4(normalize(dir), envLgt_param_0.x * 0.25f));
    env.xyz /= env.w;
    return lerp(env.xyz, luminance(env.xyz), desaturate);
}

float4 ps_main(VS_OUTPUT IN) : COLOR
{
    // normal map: xy = tangent space normal, w = specular mask
    float4 nmap = tex2D(normalMapSampler, IN.uv);
    float3 n = unpack_normal(nmap.xy, mtl_param_1.y);
    float3 N = normalize(mul(n, float3x3(IN.tangent, IN.binormal, IN.normal)));
    float specMask = nmap.w * mtl_param_2.y;
    float3 V = IN.view;
    float3 L = normalize(-keyLgt_param_0.xyz);
    float3 H = normalize(L + V);

    // view ray through a point 3000 units in front of the camera, seen from a cube map centre 800 units above the ground
    float3 I = normalize(EyePt.xyz - V * 3000.0f - float3(0.0f, 800.0f, 0.0f));
    float3 T = refract(I, N, mtl_param_2.z); // mtl_param_2.z = refraction index ratio
    float coverage = stadium_coverage(IN.worldPos.xyz);

    // x = key light, y = environment
    float2 diff, spec;
    float2 specExp = float2(mtl_param_2.x * keyLgt_param_3.w, mtl_param_2.x * envLgt_param_0.z * 0.05f);

    // key light (keyLgt_param_3: x = diffuse wrap, y = diffuse exponent)
    float NdotL = dot(normalize(L * keyLgt_param_3.x + N), L);
    float NdotH = saturate(dot(H, N));
    float4 key = lit(NdotL, NdotH, specExp.x);
    diff.x = pow(key.y, keyLgt_param_3.y) * coverage;
    spec.x = key.z * coverage;

    // environment specular (RGB / A encoded cube map)
    float3 envSpec = sample_environment(reflect(I, N), 0.6f);
    float envPow = pow(luminance(envSpec), specExp.y);
    float fresnel = lerp(envLgt_param_1.z, 1.0f, 1.0f - abs(dot(N, V)));
    diff.y = 1.0f;
    spec.y = envPow * envLgt_param_0.y * saturate(1.0f - fresnel) + envPow * saturate(fresnel);
    spec *= diff;

    float3 specColor = keyLgt_param_2.xyz * (spec.x * keyLgt_param_2.w) + envSpec * (spec.y * envLgt_param_0.x);

    float3 refraction = sample_environment(T, 0.4f) * mtl_param_2.w;

    float3 color = env_diffuse(N, IN.worldPos.y) * envLgt_param_0.w * mtl_param_1.x + refraction;
    color = specColor * specMask + color;
    color = apply_overlay(color);

    float4 result;
    result.w = 1.0f - mtl_param_2.x * 0.1f;
    result.xyz = sqrt(color);
    return result;
}

technique basic
{
    pass P0
    {
        ColorWriteEnable = 15;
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
