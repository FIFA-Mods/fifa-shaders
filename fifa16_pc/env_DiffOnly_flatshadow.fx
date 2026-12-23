// env_DiffOnly_flatshadow.fx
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

float4 PixelOutputConstants = { 1.0f, 1.0f, 1.0f, 1.0f };

cbuffer FlatShadowCBuff
{
    float flatshadow_intensity;
    float flatindirectshadow_intensity;
    float flatindirectshadow_power;
    float flatshadow_QUAD_LENGTH;
    float4 flatshadow_QuadLengthsLoD;
};

SamplerState Sampler_PitchFlatShadow = sampler_state
{
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = None;
    AddressU = Clamp;
    AddressV = Clamp;
    BorderColor = float4(1.0f, 1.0f, 1.0f, 1.0f);
};

Texture2D PitchFlatShadowTiles;
Texture2D PitchFlatIndirectShadowTiles;
Buffer<float4> PitchFlatShadowQuadBuffer;    // not used, real type unknown
Texture2D stadiumShadowMap;

// ambient light as spherical harmonics, 9 coefficients per colour
struct SH_DATA
{
    float r[9];
    float g[9];
    float b[9];
    float unused;
};
StructuredBuffer<SH_DATA> in_sh_data;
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
    float2 uv : TEXCOORD0;
};

struct VS_OUTPUT
{
    float2 uv : TEXCOORD0;
    float4 shadowPos : TEXCOORD8;
    float3 normal : TEXCOORD3;
    float4 position : SV_POSITION;
};

VS_OUTPUT vs_main(VS_INPUT IN)
{
    VS_OUTPUT OUT;
    float4 pos = float4(IN.position, 1.0f);
    OUT.uv = IN.uv;
    OUT.shadowPos = mul(pos, World);
    OUT.normal = float3(0.0f, 1.0f, 0.0f);
    OUT.position = mul(pos, WorldViewProjection);
    return OUT;
}

float sh_light(float c[9], float basis[9])
{
    static const float band[9] = { 1.0f, 2.0f / 3.0f, 2.0f / 3.0f, 2.0f / 3.0f, 0.25f, 0.25f, 0.25f, 0.25f, 0.25f };
    float light = 0.0f;
    for (int i = 0; i < 9; i++)
        light += c[i] * basis[i] * band[i];
    return light;
}

float3 sh_ambient(float3 n)
{
    float r[9], g[9], b[9];
    int i;
    for (i = 0; i < 9; i++)
    {
        r[i] = in_sh_data[0].r[i];
        g[i] = in_sh_data[0].g[i];
        b[i] = in_sh_data[0].b[i];
    }
    float basis[9];
    basis[0] = 0.2820948f;
    basis[1] = -0.48860252f * n.y;
    basis[2] = 0.48860252f * n.z;
    basis[3] = -0.48860252f * n.x;
    basis[4] = 1.0925485f * n.x * n.y;
    basis[5] = -1.0925485f * n.y * n.z;
    basis[6] = 0.9461747f * n.z * n.z - 0.31539157f;
    basis[7] = -1.0925485f * n.x * n.z;
    basis[8] = 0.54627424f * (n.x * n.x - n.y * n.y);
    return float3(sh_light(r, basis), sh_light(g, basis), sh_light(b, basis));
}

float4 ps_textured(VS_OUTPUT IN) : SV_TARGET
{
    float4 color = diffuseTexture.Sample(Sampler_LinearWrap, IN.uv);
    color.xyz *= color.xyz;
    clip(color.w - 1.0f / 16.0f);
    float3 albedo = color.xyz * env_mtl_brightness;
    float4 result;
    result.xyz = albedo;
    result.w = color.w;

    // debug views, the bits select what is visible
    if (debug & 1)
    {
        if (debug == 3)
            result.xyz = albedo;
        else
        {
            result.xyz = (debug & 4) ? 1.0f : 0.0f;
            if (debug & 2) result.xyz *= albedo;
        }
    }
    return result;
}

float4 ps_pbr(VS_OUTPUT IN) : SV_TARGET
{
    float4 color = diffuseTexture.Sample(Sampler_LinearWrap, IN.uv);
    color.xyz *= color.xyz;
    clip(color.w - 1.0f / 16.0f);
    float3 albedo = color.xyz;
    float3 light = sh_ambient(IN.normal) + sun_color.xyz * sun_color.w;
    return float4(albedo * light, color.w);
}

technique textured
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
        PixelShader = compile ps_5_0 ps_textured();
    }
}

technique pbr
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
        PixelShader = compile ps_5_0 ps_pbr();
    }
}
