// wipe_diffcoeffenvbump.fx
// build: tools/fxtool.py build (D3DCompiler_46) - output is byte-identical to the FIFA 16 .fxo

string MatrixOrder = "gl";

SamplerState Sampler_LinearWrap = sampler_state
{
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = Linear;
    AddressU = Wrap;
    AddressV = Wrap;
};

SamplerState Sampler_AnisoWrap = sampler_state
{
    MinFilter = Anisotropic;
    MagFilter = Linear;
    MipFilter = Linear;
    AddressU = Wrap;
    AddressV = Wrap;
    MaxAnisotropy = 2;
};

SamplerState Sampler_LinearBorder = sampler_state
{
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = Linear;
    AddressU = Border;
    AddressV = Border;
};

SamplerState Sampler_LinearClamp = sampler_state
{
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = Linear;
    AddressU = Clamp;
    AddressV = Clamp;
};

SamplerState Sampler_PointWrap = sampler_state
{
    MinFilter = Point;
    MagFilter = Point;
    MipFilter = Point;
    AddressU = Wrap;
    AddressV = Wrap;
};

SamplerState Sampler_PointClamp = sampler_state
{
    MinFilter = Point;
    MagFilter = Point;
    MipFilter = None;
    AddressU = Clamp;
    AddressV = Clamp;
};

cbuffer CoverageMap < string MATERIAL = "true"; >
{
    float4 coveragemap_param_0 : global = { 0.0f, 1.0f, 0.0f, 0.0f };
    float4 coveragemap_param_1 : global = { 1.0f, 1.0f, 0.0f, 0.0f };
};

float4 envLgt_param_0 = { 50.0f, 0.0065f, 0.0001f, 1.136f };
float4 envLgt_param_1 = { 0.0f, 0.036f, -3.0f, 155.8f };
float4 keyLgt_param_0 = { -1.0f, 1.0f, 0.0f, 0.0f };
float4 keyLgt_param_1 = { 1.0f, 1.0f, 1.0f, 1.156f };
float4 keyLgt_param_2 = { 1.0f, 1.0f, 1.0f, 1.0f };
float4 keyLgt_param_3 = { 0.039f, 1.212f, 0.0f, 39.61f };
float4 mtl_param_0 = { 0.82f, 0.38294f, 0.38294f, 0.0f };
float4 mtl_param_1 = { 1.247f, 0.4416f, 0.0f, 0.0f };
float4 mtl_param_2 = { 46.36f, 0.2727f, 1.0f, 1.0f };
float4 shadow_param_0 = { 1.0f, 0.017f, 0.0f, 0.0f };
float4x4 ViewInverse : ViewInverse;
float4x4 World : World;
float4x4 WorldViewProjection : WorldViewProjection;
float4 EyePt : EyePt = { 0.0f, 0.0f, 0.0f, 0.0f };
float enableSelfShadowing : global = 0.0f;

Texture2D diffuseTexture;
Texture2D normalMap;
Texture2D coeffMap;
TextureCube envDiffuseTexture;
TextureCube cubicEnvMap;
TextureCube envSpecTexture;

float4 PixelOutputConstants = { 1.0f, 1.0f, 1.0f, 1.0f };

struct VS_INPUT
{
    float3 position : POSITION0;
    float3 normal : NORMAL0;
    float3 tangent : TANGENT0;
    float2 uv : TEXCOORD0;
    float4 color : COLOR0;
};

struct VS_OUTPUT
{
    float4 color : COLOR0;
    float2 uv : TEXCOORD0;
    float3 normal : TEXCOORD1;
    float4 worldPos : TEXCOORD2;
    float3 reflection : TEXCOORD3;
    float3 view : TEXCOORD4;
    float3 tangent : TEXCOORD5;
    float3 binormal : TEXCOORD6;
    float4 position : SV_POSITION;
};

VS_OUTPUT vs_main(VS_INPUT IN)
{
    VS_OUTPUT OUT;
    float4 pos = float4(IN.position, 1.0f);
    OUT.color = IN.color;
    OUT.uv = IN.uv;
    OUT.normal = normalize(mul(IN.normal, (float3x3)World));
    OUT.worldPos = mul(pos, World);
    OUT.view = normalize(EyePt.xyz - OUT.worldPos.xyz);
    OUT.reflection = reflect(-OUT.view, OUT.normal);
    OUT.tangent = normalize(mul(IN.tangent, (float3x3)World));
    OUT.binormal = cross(OUT.normal, OUT.tangent);
    OUT.position = mul(pos, WorldViewProjection);
    return OUT;
}

float luminance(float3 c) { return dot(c, float3(0.299f, 0.587f, 0.114f)); }

// light from all sides; light from below fades out between 1x and 2x envLgt_param_1.w height
float3 env_diffuse(float3 n, float height)
{
    float4 envTexture = envDiffuseTexture.Sample(Sampler_LinearClamp, n);
    float3 env = envTexture.xyz / envTexture.w;
    env = env * env + envLgt_param_1.y;
    env = lerp(env, luminance(env), envLgt_param_1.x);
    return env * (1.0f - saturate(-n.y) * saturate((height - envLgt_param_1.w) / envLgt_param_1.w));
}

// lighting in the style of FIFA 14
float4 ps_main(VS_OUTPUT IN) : SV_TARGET
{
    float4 base = diffuseTexture.Sample(Sampler_LinearWrap, IN.uv);
    base.xyz *= base.xyz;
    base *= IN.color;
    clip(base.w - 1.0f / 256.0f);

    float3 v = IN.view;
    float3 l = normalize(-keyLgt_param_0.xyz);
    float3 h = normalize(l + v);
    float3 bump;
    bump.xy = (normalMap.Sample(Sampler_LinearWrap, IN.uv).xy * 2.0f - 1.0f) * mtl_param_1.y;
    bump.z = 1.0f;
    float3 n = normalize(mul(normalize(bump), float3x3(IN.tangent, IN.binormal, IN.normal)));

    // coeffMap: x = gloss, y = specular, z = ambient occlusion, w = amount of the constant tint (mtl_param_0)
    float4 coeff = coeffMap.Sample(Sampler_LinearWrap, IN.uv);
    float gloss = lerp(mtl_param_2.x, mtl_param_2.x * 1.75f, coeff.x * 2.0f - 1.0f);
    coeff.yzw *= mtl_param_2.yzw;

    // x = key light, y = environment
    float2 diff, spec;

    // key light (keyLgt_param_3: x = diffuse wrap, y = diffuse exponent, w = specular exponent)
    float NdotL = dot(normalize(l * keyLgt_param_3.x + n), l);
    float NdotH = saturate(dot(h, n));
    float4 key = lit(NdotL, NdotH, gloss * keyLgt_param_3.w);
    diff.x = pow(key.y, keyLgt_param_3.y);
    spec.x = key.z;

    // reflection of the environment (RGB / A encoded cube map)
    float4 envTexture = envSpecTexture.Sample(Sampler_LinearClamp, normalize(IN.reflection));
    float3 envSpec = envTexture.xyz / envTexture.w;
    envSpec *= envSpec;
    float envPow = pow(luminance(envSpec), gloss * envLgt_param_0.z * 0.05f);
    float fresnel = lerp(envLgt_param_1.z, 1.0f, 1.0f - abs(dot(n, v)));
    diff.y = 1.0f;
    spec.y = envPow * envLgt_param_0.y * saturate(1.0f - fresnel) + envPow * saturate(fresnel);

    spec *= diff;
    float3 specColor = keyLgt_param_2.xyz * (spec.x * keyLgt_param_2.w) + envSpec * (spec.y * envLgt_param_0.x);
    specColor *= coeff.y;

    diff *= float2(keyLgt_param_1.w, envLgt_param_0.w);
    float3 diffColor = keyLgt_param_1.xyz * diff.x + env_diffuse(n, IN.worldPos.y) * diff.y;
    float3 albedo = base.xyz + mtl_param_0.xyz * coeff.w;
    float3 color = diffColor * albedo * mtl_param_1.x + specColor;
    return saturate(float4(color * saturate(coeff.z), base.w));
}

technique basic
{
    pass P0
    {
        AlphaBlendEnable = true;
        SrcBlend = SrcAlpha;
        DestBlend = InvSrcAlpha;
        ColorWriteEnable = 7;
        ZEnable = true;
        ZWriteEnable = true;
        CullMode = CW;
        VertexShader = compile vs_5_0 vs_main();
        PixelShader = compile ps_5_0 ps_main();
    }
}
