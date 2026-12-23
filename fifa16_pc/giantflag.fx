// giantflag.fx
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

cbuffer GiantFlagConstantBuffer
{
    float4 ambientLightCol;
    float4 covBrgtLightCol;
    float4 covDarkLightCol;
    float4 noise;
    float edgeAmplitude;
    float edgeFrequency;
    float edgeWaviness;
    float waviness;
    float4 rotationInverseTransposeXAxis;
    float4 rotationInverseTransposeYAxis;
    float4 rotationInverseTransposeZAxis;
    float4 rotationInverseTransposeWAxis;
};

cbuffer GiantFlagDynamicBuffer
{
    float frameTime;
};

Texture2D GiantFlagTexture;
Texture2D GiantFlagLightMapAmbient;
Texture2D GiantFlagLightMapDynamic;
Texture2D GiantFlagLightMapBasis;
Texture2D GiantFlagNormalMap;

SamplerState GiantFlagSampler = sampler_state
{
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = Linear;
    AddressU = Clamp;
    AddressV = Clamp;
};

SamplerState GiantFlagNormalsSampler = sampler_state
{
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = Linear;
    AddressU = Wrap;
    AddressV = Wrap;
};

float ambientMin = 0.15f;

struct VS_INPUT
{
    float4 position : POSITION0;
    float2 uv : TEXCOORD0;
};

struct VS_OUTPUT
{
    float4 position : SV_POSITION;
    float2 uv : TEXCOORD0;
    float2 uvNormal1 : TEXCOORD1;        // the two samples of the normal map move at different speeds
    float2 uvNormal2 : TEXCOORD2;
};

static const float PI = 3.14159265f;

VS_OUTPUT vs_main(VS_INPUT IN)
{
    VS_OUTPUT OUT;
    float3 pos = IN.position.xyz;
    // waves in the middle, noise.xy = two frequencies
    float4 phase = pos.xzxz * noise.xxyy + frameTime;
    float2 wave;
    wave.x = cos(phase.x) * cos(phase.z + pos.y);
    wave.y = sin(phase.y) * sin(phase.w);
    wave *= waviness;
    float edge = cos(pos.x * pos.z * edgeFrequency + frameTime) * edgeWaviness * edgeAmplitude;
    pos += float3(edge, wave.x + wave.y, edge);
    OUT.position = mul(float4(pos, 1.0f), WorldViewProjection);
    OUT.uv = IN.uv;
    OUT.uvNormal1 = float2(IN.uv.x, IN.uv.y + frameTime / (2.0f * PI));
    OUT.uvNormal2 = float2(IN.uv.x, IN.uv.y + frameTime / (3.0f * PI));
    return OUT;
}

float4 ps_main(VS_OUTPUT IN) : SV_TARGET
{
    float3 n = GiantFlagNormalMap.Sample(GiantFlagNormalsSampler, IN.uvNormal1).xyz * 2.0f - 1.0f;
    n += GiantFlagNormalMap.Sample(GiantFlagNormalsSampler, IN.uvNormal2).xyz * 2.0f - 1.0f;
    n = normalize(n);
    n = float3(-n.x, n.z, n.y);

    // light map with three directions (the x of the second one differs from the usual basis: -1 / sqrt(6))
    float3 amount;
    amount.x = dot(n, float3(-1.0f / sqrt(6.0f), -1.0f / sqrt(2.0f), 1.0f / sqrt(3.0f)));
    amount.y = dot(n, float3(-1.0f / sqrt(2.0f), 1.0f / sqrt(2.0f), 1.0f / sqrt(3.0f)));
    amount.z = dot(n, float3(sqrt(2.0f / 3.0f), 0.0f, 1.0f / sqrt(3.0f)));
    float3 basis = GiantFlagLightMapBasis.Sample(GiantFlagSampler, IN.uv).xyz * 2.0f - 1.0f;
    float directional = max(0.0f, basis.x * amount.x + basis.y * amount.y + basis.z * amount.z);
    float3 ambient = max(directional, 0.5f) * ambientLightCol.xyz;
    float4 dynamicLight = GiantFlagLightMapDynamic.Sample(GiantFlagSampler, IN.uv);
    float3 light = dynamicLight.xyz * (dynamicLight.w * 2.0f) * directional + ambient;

    // the waves move the picture a little
    float2 offset = n.x * rotationInverseTransposeXAxis.xz + n.y * rotationInverseTransposeYAxis.xz + n.z * rotationInverseTransposeZAxis.xz;
    float3 color = GiantFlagTexture.Sample(GiantFlagSampler, IN.uv + offset / 256.0f).xyz;
    return float4(color * color * light, 1.0f);
}

technique animategiantflag
{
    pass p0
    {
        AlphaBlendEnable = true;
        SrcBlend = SrcAlpha;
        DestBlend = InvSrcAlpha;
        ZEnable = true;
        ZWriteEnable = true;
        CullMode = None;
        VertexShader = compile vs_5_0 vs_main();
        PixelShader = compile ps_5_0 ps_main();
    }
}
