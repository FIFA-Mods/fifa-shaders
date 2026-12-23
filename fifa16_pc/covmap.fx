// covmap.fx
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

float4x4 World : covmap;
float4x4 ViewProjection : covmap;
float clipHeight : covmap = 500.0f;

struct VS_INPUT
{
    float3 position : POSITION0;
    float2 uv : TEXCOORD0;
    float2 uvLightmap : TEXCOORD1;
    float2 uvIrradiance : TEXCOORD2;
};

struct VS_OUTPUT
{
    float2 uv : TEXCOORD0;
    float2 uvLightmap : TEXCOORD1;
    float2 uvIrradiance : TEXCOORD2;
    float4 position : SV_POSITION;
    float4 worldPos : TEXCOORD3;
};

struct PS_OUTPUT
{
    float4 ambient : SV_TARGET;
    float4 key : SV_TARGET1;
    float4 basis : SV_TARGET2;
};

struct VS_INPUT_COPY
{
    float4 position : POSITION0;         // xy = position, zw = uv
};

struct VS_OUTPUT_COPY
{
    float2 uv : TEXCOORD0;
    float4 position : SV_POSITION;
};

VS_OUTPUT vs_main(VS_INPUT IN)
{
    VS_OUTPUT OUT;
    OUT.uv = IN.uv;
    OUT.uvLightmap = IN.uvLightmap;
    OUT.uvIrradiance = IN.uvIrradiance;
    float4 worldPos = mul(float4(IN.position, 1.0f), World);
    OUT.position = mul(worldPos, ViewProjection);
    OUT.worldPos = worldPos;
    return OUT;
}

// light maps of everything below clipHeight
PS_OUTPUT ps_lightmap(VS_OUTPUT IN)
{
    PS_OUTPUT OUT;
    clip(clipHeight - IN.worldPos.y);
    clip(diffuseTexture.Sample(Sampler_LinearWrap, IN.uv).w - 0.125f);
    OUT.ambient = lmAmbientMap.Sample(Sampler_LinearWrap, IN.uvLightmap);
    OUT.key = lmKeyLgtMap.Sample(Sampler_LinearWrap, IN.uvLightmap);
    OUT.basis = lmBasisMap.Sample(Sampler_LinearWrap, IN.uvLightmap);
    return OUT;
}

float4 ps_irradiance(VS_OUTPUT IN) : SV_TARGET
{
    clip(clipHeight - IN.worldPos.y);
    float3 light;
    [branch] if (useRadiosity)
        light = irradianceTexture.Sample(Sampler_AnisoWrap, IN.uvIrradiance).xyz;
    else
        light = 1.0f;
    return float4(light, 1.0f);
}

VS_OUTPUT_COPY vs_copy(VS_INPUT_COPY IN)
{
    VS_OUTPUT_COPY OUT;
    OUT.uv = IN.position.zw;
    OUT.position = float4(IN.position.xy, 0.0f, 1.0f);
    return OUT;
}

float4 ps_copy(VS_OUTPUT_COPY IN) : SV_Target
{
    return diffuseTexture.Sample(Sampler_LinearWrap, IN.uv);
}

technique lightmap
{
    pass P0
    {
        AlphaBlendEnable = false;
        ZEnable = true;
        ZWriteEnable = true;
        CullMode = None;
        VertexShader = compile vs_5_0 vs_main();
        PixelShader = compile ps_5_0 ps_lightmap();
    }
}

technique irradianceTechnique
{
    pass P0
    {
        AlphaBlendEnable = false;
        ZEnable = true;
        ZWriteEnable = true;
        CullMode = None;
        VertexShader = compile vs_5_0 vs_main();
        PixelShader = compile ps_5_0 ps_irradiance();
    }
}

technique copy
{
    pass P0
    {
        AlphaBlendEnable = false;
        ZEnable = false;
        ZWriteEnable = false;
        CullMode = None;
        VertexShader = compile vs_5_0 vs_copy();
        PixelShader = compile ps_5_0 ps_copy();
    }
}
