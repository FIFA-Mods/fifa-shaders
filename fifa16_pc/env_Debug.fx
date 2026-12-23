// env_Debug.fx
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

cbuffer GenericCB_SHARED : register(b0)
{
    float4x4 ViewProjection;
    float4x4 ViewInverse;
    float4 EyePt;
    float4 Time : Time = { 0.0f, 0.0f, 0.0f, 0.0f };
};

cbuffer GenericPerDrawCallCB_SHARED : register(b1)
{
    float4x4 WorldViewProjection : WorldViewProjection;
    float4x4 World : World;
};

cbuffer PerStadium < string UNMANAGED = "true"; >
{
    int bakingLightprobe = 0;
    int hwLevelOfDetails = 3;
    int pitchSprayEnabled = 1;
};

cbuffer GenericLightingCB_SHARED : register(b3)
{
    float4x4 shadowMapLightViewProj;
    float4 sun_direction;
    float4 sun_color;
    float4 back_light_color;
    float benchplayerShadowAO;
    int hasRadiosity;
    int debug;
};

float lgtMap_useDynamicEncoding : global = 1.0f;
float env_mtl_brightness : global = 1.0f;
float4 env_mix_aux : global = { 1.0f, 1.0f, 0.0f, 0.0f };

Texture2D diffuseTexture;

cbuffer LightmapEnvironment
{
    float4 lgtmap_param_1 = { 1.0f, 1.0f, 1.0f, 1.0f };
    float4 lgtMap_shadowColour = { 1.0f, 1.0f, 1.0f, 1.0f };
    float4 lgtMap_highlightColour = { 1.0f, 1.0f, 1.0f, 1.0f };
    float4 lgtMap_blendParams = { 0.2f, 1.0f, 1.0f, 1.0f };
    float2 lgtMap_colourParams = { 0.5f, 0.0f };
    float lgtMap_minDirect = 0.0f;
};

Texture2D lmAmbientMap;
Texture2D lmKeyLgtMap;
Texture2D lmBasisMap;

float4 PixelOutputConstants = { 1.0f, 1.0f, 1.0f, 1.0f };
int useRadiosity = 0;

Texture2D irradianceTexture;
Texture2D occlusionMap_dry;
Texture2D occlusionMap_wet;

int lightmap_shader_debug = 0;
int lightmap_is_ao = 0;

Texture2D stadiumShadowMap;
Buffer<float4> in_sh_data;    // not used, real type unknown
Texture1DArray skin_indirect_brdf;
TextureCube INDIRECT_DIFFUSE_TEXTURE;

SamplerState INDIRECT_DIFFUSE_SAMPLER = sampler_state
{
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = Linear;
    AddressU = Clamp;
    AddressV = Clamp;
};

TextureCube INDIRECT_SPECULAR_TEXTURE;

SamplerState INDIRECT_SPECULAR_SAMPLER = sampler_state
{
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = Linear;
    AddressU = Clamp;
    AddressV = Clamp;
};

float metallic = 0.0f;
float roughness = 1.0f;
float min_roughness = 0.0f;
float specular = 1.0f;
float bumpiness = 1.0f;
float aoScale = 1.0f;
float fakeAOScale = 1.0f;
float4 primeSpecColor;
float fake_ao;
float sh_strength = 1.0f;
float static_indirect_strength = 0.0f;

struct VS_INPUT
{
    float3 position : POSITION0;
    float4 normal : NORMAL0;
    float2 uv : TEXCOORD0;
    float2 uvLightmap : TEXCOORD1;
    float2 uvIrradiance : TEXCOORD2;
};

struct VS_OUTPUT
{
    float2 uv : TEXCOORD0;
    centroid float2 uvLightmap : TEXCOORD6;
    centroid float2 uvIrradiance : TEXCOORD9;
    float3 normal : TEXCOORD3;
    float4 position : SV_POSITION;
};

VS_OUTPUT vs_main(VS_INPUT IN)
{
    VS_OUTPUT OUT;
    float4 pos = float4(IN.position, 1.0f);
    OUT.uv = IN.uv;
    OUT.uvLightmap = IN.uvLightmap;
    OUT.uvIrradiance = IN.uvIrradiance;
    OUT.normal = normalize(mul(IN.normal.xyz, (float3x3)World));
    OUT.position = mul(pos, WorldViewProjection);
    return OUT;
}

// light maps: RGB * (A * 2) with the dynamic encoding, RGB / A otherwise; gamma 2.0
float4 sample_lightmap(Texture2D map, float2 uv)
{
    float4 light = map.Sample(Sampler_AnisoWrap, uv);
    light.xyz *= lgtMap_useDynamicEncoding > 0.0f ? light.w * 2.0f : 1.0f / light.w;
    light.xyz *= light.xyz;
    return light;
}

float4 ps_main(VS_OUTPUT IN) : SV_TARGET
{
    return sample_lightmap(lmAmbientMap, IN.uvLightmap) + sample_lightmap(lmKeyLgtMap, IN.uvLightmap);
}

technique LightmapsOnly
{
    pass P0
    {
        AlphaBlendEnable = false;
        ColorWriteEnable = 7;
        ZEnable = true;
        ZWriteEnable = true;
        CullMode = CW;
        VertexShader = compile vs_5_0 vs_main();
        PixelShader = compile ps_5_0 ps_main();
    }
}
