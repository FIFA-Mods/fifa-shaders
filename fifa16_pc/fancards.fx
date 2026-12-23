// fancards.fx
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

float4 PixelOutputConstants = { 1.0f, 1.0f, 1.0f, 1.0f };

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
TextureCube envDiffuseTexture;
TextureCube cubicEnvMap;
Texture2D SkinningTexture;

float4x4 ViewProjection : ViewProjection;

cbuffer FanCardsRebindConstantBuffer
{
    float cardSize;
    float tiltAngle;
    float3 maxTranslationJitter;
    float3 maxRotationJitter;
    float3 primaryColor;
    float3 secondaryColor;
    float3 vertexNormal;
};

cbuffer FanCardsPerFrameConstantBuffer
{
    float frameTime;
    float4 eyePosition;
};

Texture2D FanCardsTexture;

SamplerState FanCardsTextureSampler = sampler_state
{
    MinFilter = Point;
    MagFilter = Point;
    MipFilter = Point;
    AddressU = Clamp;
    AddressV = Clamp;
};

StructuredBuffer<uint> AnimPropMask;

uint rightHandEndBoneIndex = 25;
float4 fullWeight = { 1.0f, 1.0f, 1.0f, 1.0f };
float4 fancards_bounce_light_contribution = { 1.0f, 1.0f, 1.0f, 1.0f };
float3 vertexTranslationOffset = { -30.0f, 110.0f, 35.0f };
float2 fresnelCore_KeyEnv = { 0.3f, 0.1f };
float2 ambientMinDifSpec = { 0.25f, 0.5f };
float ambientMin = 0.15f;
uint PROP_MASK_FANCARD = 4;

struct VS_INPUT
{
    float3 position : POSITION0;
    float2 uv : TEXCOORD0;
    float4 offset : TEXCOORD1;      // w = angle
    float2 unused : TEXCOORD2;
    float4 light : TEXCOORD3;       // xyz = light from all sides, w = light of the sun
    uint spectator : TEXCOORD4;
};

struct VS_OUTPUT
{
    float4 position : SV_POSITION;
    float4 color : COLOR0;
    float4 light : TEXCOORD0;
    float3 normal : NORMAL0;
    float3 view : TEXCOORD1;
    float3 worldPos : POSITION0;
};

// SkinningTexture has one line per spectator and three texels per bone
float4x3 bone_matrix(uint bone, uint spectator)
{
    float3x4 m;
    m[0] = SkinningTexture.Load(int3(bone * 3, spectator, 0));
    m[1] = SkinningTexture.Load(int3(bone * 3 + 1, spectator, 0));
    m[2] = SkinningTexture.Load(int3(bone * 3 + 2, spectator, 0));
    return transpose(m);
}

VS_OUTPUT vs_textured(VS_INPUT IN)
{
    VS_OUTPUT OUT;
    // the card is in the right hand
    float4x3 m = bone_matrix(rightHandEndBoneIndex, IN.spectator) * fullWeight.x;
    float3 position = mul(float4(IN.position * cardSize + vertexTranslationOffset, 1.0f), m);
    float sine, cosine;
    sincos(IN.offset.w, sine, cosine);
    float4x3 world = float4x3(cosine, 0.0f, -sine, 0.0f, 1.0f, 0.0f, sine, 0.0f, cosine, IN.offset.xyz);
    position = mul(float4(position, 1.0f), world);
    OUT.position = mul(float4(position, 1.0f), ViewProjection);
    float4 color = FanCardsTexture.SampleLevel(FanCardsTextureSampler, IN.uv, 0.0f);
    OUT.color.xyz = lerp(secondaryColor, color.xyz, color.w);
    // 0 = no card
    OUT.color.w = AnimPropMask[IN.spectator] & PROP_MASK_FANCARD;
    OUT.light = IN.light * IN.light;
    OUT.normal = mul(vertexNormal, (float3x3)world);
    OUT.view = normalize(eyePosition.xyz - position);
    OUT.worldPos = position;
    return OUT;
}

VS_OUTPUT vs_stamp(VS_INPUT IN)
{
    VS_OUTPUT OUT;
    // the card is in the right hand
    float4x3 m = bone_matrix(rightHandEndBoneIndex, IN.spectator) * fullWeight.x;
    float3 position = mul(float4(IN.position * cardSize + vertexTranslationOffset, 1.0f), m);
    float sine, cosine;
    sincos(IN.offset.w, sine, cosine);
    float4x3 world = float4x3(cosine, 0.0f, -sine, 0.0f, 1.0f, 0.0f, sine, 0.0f, cosine, IN.offset.xyz);
    position = mul(float4(position, 1.0f), world);
    OUT.position = mul(float4(position, 1.0f), ViewProjection);
    float3 color = FanCardsTexture.SampleLevel(FanCardsTextureSampler, IN.uv, 0.0f).xyz;
    OUT.color.xyz = lerp(primaryColor, secondaryColor, color);
    // 0 = no card
    OUT.color.w = AnimPropMask[IN.spectator] & PROP_MASK_FANCARD;
    OUT.light = IN.light * IN.light;
    OUT.normal = mul(vertexNormal, (float3x3)world);
    OUT.view = normalize(eyePosition.xyz - position);
    OUT.worldPos = position;
    return OUT;
}

float luminance(float3 c) { return dot(c, float3(0.299f, 0.587f, 0.114f)); }

float4 ps_main(VS_OUTPUT IN) : SV_TARGET
{
    float3 n = normalize(IN.normal);
    float3 v = IN.view;

    // reflection of the environment, blurred at the edges
    float3 r = reflect(-v, n);
    float NdotV = abs(dot(n, v));
    float2 weight = float2(1.0f - NdotV, NdotV);
    weight *= weight;
    weight *= weight;
    float edge = weight.x;
    float lod = edge + saturate(1.01f - mtl_param_2.x * 0.002f);
    float4 envTexture = envDiffuseTexture.SampleLevel(Sampler_LinearClamp, lerp(r, n, edge), lod);
    float3 envSpecular = envTexture.xyz / envTexture.w;
    envSpecular *= saturate((1.0f - envLgt_param_0.y) * (edge + weight.y * fresnelCore_KeyEnv.y) + envLgt_param_0.y);

    float2 envScale = envLgt_param_0.wx * mtl_param_2.z;
    envSpecular *= envScale.y * IN.light.w;
    // less light on the sides that look away from a point 5000 units above the centre
    float facing = saturate(dot(normalize(float3(0.0f, 5000.0f, 0.0f) - IN.worldPos), n));
    float3 ambient = max(facing * fancards_bounce_light_contribution.xyz, ambientMin) * IN.light.xyz;
    envSpecular *= ambient;

    float3 l = normalize(-keyLgt_param_0.xyz);
    float3 h = normalize(l + v);
    float NdotL = saturate(dot(n, l)) * IN.light.w * mtl_param_2.z;
    float NdotH = saturate(dot(h, n));
    envTexture = envDiffuseTexture.SampleLevel(Sampler_LinearClamp, n, 5.0f);
    float3 envDiffuse = envTexture.xyz / envTexture.w + envLgt_param_1.y;
    envDiffuse = lerp(envDiffuse, luminance(envDiffuse), envLgt_param_1.x) * envScale.x;
    float3 specularLight = keyLgt_param_2.xyz * keyLgt_param_2.w * (pow(NdotH, mtl_param_2.x) * IN.light.w) + envSpecular;
    specularLight *= mtl_param_2.y * 0.2f;
    float3 diffuseLight = envDiffuse * ambient + keyLgt_param_1.xyz * keyLgt_param_1.xyz * keyLgt_param_1.w * NdotL;
    float3 result = diffuseLight * (IN.color.xyz * IN.color.xyz) + specularLight;
    if (IN.color.w < 0.1f)
        clip(-1.0f);
    return float4(result, 1.0f);
}

technique AnimateFanCardsTextured
{
    pass p0
    {
        AlphaBlendEnable = true;
        SrcBlend = SrcAlpha;
        DestBlend = InvSrcAlpha;
        ZEnable = true;
        ZWriteEnable = true;
        CullMode = None;
        VertexShader = compile vs_5_0 vs_textured();
        PixelShader = compile ps_5_0 ps_main();
    }
}

technique AnimateFanCardsColorStamp
{
    pass p0
    {
        AlphaBlendEnable = true;
        SrcBlend = SrcAlpha;
        DestBlend = InvSrcAlpha;
        ZEnable = true;
        ZWriteEnable = true;
        CullMode = None;
        VertexShader = compile vs_5_0 vs_stamp();
        PixelShader = compile ps_5_0 ps_main();
    }
}
