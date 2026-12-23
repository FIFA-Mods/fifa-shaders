// crowd_lightmap.fx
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

float lgtMap_useDynamicEncoding : global = 1.0f;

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
Texture2D diffuseTexture;

int useRadiosity = 0;

Texture2D irradianceTexture;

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

float4x4 World : crowd;
float4x4 ViewProjection : crowd;
float nonpersistentTransmission;
int usePBR;

Texture2D seatsDepthTexture;

SamplerState depthSampler = sampler_state
{
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = Linear;
    AddressU = Clamp;
    AddressV = Clamp;
};

Texture2D nonpersistentDepthTexture;

SamplerState nonpesistentDepthSampler = sampler_state
{
    MinFilter = Linear;
    MagFilter = Point;
    MipFilter = Point;
    AddressU = Clamp;
    AddressV = Clamp;
};

struct VS_INPUT
{
    float3 position : POSITION0;
    float3 normal : NORMAL0;
    float2 uv : TEXCOORD0;
    float2 uvLightmap : TEXCOORD1;
    float2 uvIrradiance : TEXCOORD2;
};

struct VS_OUTPUT
{
    float4 uv : TEXCOORD0;          // zw = light map
    float4 position : SV_POSITION;
    float2 uvScreen : TEXCOORD1;
    float2 depth : TEXCOORD2;       // z and w
    float2 uvIrradiance : TEXCOORD3;
    float3 normal : NORMAL0;
};

VS_OUTPUT vs_main(VS_INPUT IN)
{
    VS_OUTPUT OUT;
    OUT.uv = float4(IN.uv, IN.uvLightmap);
    float4 position = mul(mul(float4(IN.position, 1.0f), World), ViewProjection);
    OUT.position = position;
    OUT.uvScreen = position.xy * float2(0.5f, -0.5f) + 0.5f;
    OUT.depth = position.zw;
    OUT.uvIrradiance = IN.uvIrradiance;
    OUT.normal = IN.normal;
    return OUT;
}

// colours the light: lgtMap_shadowColour in dark areas, lgtMap_highlightColour in bright ones
float3 tint_light(float3 light)
{
    float bright = saturate(dot(light, float3(0.299f, 0.587f, 0.114f)) + lgtMap_colourParams.x - 0.5f);
    float3 tint = lerp(lgtMap_shadowColour.xyz, lgtMap_highlightColour.xyz, bright);
    return max(lerp(light, light * tint, lgtMap_colourParams.y), 0.0f);
}

// light on the seats: xyz = colour, w = sun
float4 ps_main(VS_OUTPUT IN) : SV_TARGET
{
    float4 depth = seatsDepthTexture.Gather(depthSampler, IN.uvScreen);
    if (IN.depth.x < min(depth.x, min(depth.y, min(depth.z, depth.w))) - 0.02f)
        discard;

    float3 ambient;
    [branch] if (useRadiosity)
        ambient = irradianceTexture.Sample(Sampler_AnisoWrap, IN.uvIrradiance).xyz;
    else
    {
        float4 ambientMap = lmAmbientMap.Sample(Sampler_AnisoWrap, IN.uv.zw);
        ambientMap.xyz *= 1.0f / max(ambientMap.w, 0.0001f);
        ambient = tint_light(lerp(lgtmap_param_1.x, ambientMap.xyz * ambientMap.xyz, lgtmap_param_1.y));
    }

    float4 key = lmKeyLgtMap.Sample(Sampler_AnisoWrap, IN.uv.zw);
    key *= key;
    float3 sun = key.www;
    float3 light = key.xyz * 2.0f;
    // behind something that is not always there: only a part of the light arrives
    if (nonpersistentDepthTexture.Sample(depthSampler, IN.uvScreen).x < IN.depth.x)
    {
        sun *= nonpersistentTransmission;
        light *= nonpersistentTransmission;
    }
    float brightness = dot(sun, float3(0.2126f, 0.7152f, 0.0722f)) * 0.5f;
    return sqrt(float4(ambient * lgtMap_blendParams.w + light, brightness));
}

technique lightmap
{
    pass P0
    {
        AlphaBlendEnable = false;
        SrcBlend = SrcAlpha;
        DestBlend = InvSrcAlpha;
        ZEnable = true;
        ZWriteEnable = true;
        CullMode = None;
        VertexShader = compile vs_5_0 vs_main();
        PixelShader = compile ps_5_0 ps_main();
    }
}
