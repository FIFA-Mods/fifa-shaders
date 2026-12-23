// adboarddigitalglowambient.fx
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

Texture2D diffuseTexture;

float4 PixelOutputConstants = { 1.0f, 1.0f, 1.0f, 1.0f };

Texture2D incandescenceMap;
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

cbuffer StadiumAdboardCB
{
    float4 adboard_scroll = { 0.0f, 0.0f, 0.0f, 0.0f };
    float2 adboard_fade = { 1.0f, 1.0f };
    float adboard_numrows = 16.0f;
    float adboard_nummeshesperboard = 1.0f;
    float4 adboardflashuv = { 0.0f, 0.0f, 0.0f, 0.0f };
};

float3 adboard_ledintensity : global = { 1.0f, 0.5f, 0.05f };
float2 adboard_ledgroundglow : global = { 5.5f, 1.0f };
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
    float4 uv : TEXCOORD0;
    float3 normal : TEXCOORD3;
    float4 position : SV_POSITION;
};

VS_OUTPUT vs_main(VS_INPUT IN)
{
    VS_OUTPUT OUT;
    float4 pos = float4(IN.position, 1.0f);
    // adboardflashuv: 1 / x and y = scale, z = offset, w = number of rows
    float x = IN.uv.x * (1.0f / adboardflashuv.x) + adboardflashuv.z;
    OUT.uv.zw = float2(x, IN.uv.y * adboardflashuv.w);
    OUT.uv.xy = float2(x, IN.uv.y * adboardflashuv.y) + adboard_scroll.zw;
    OUT.normal = float3(0.0f, 1.0f, 0.0f);
    OUT.position = mul(pos, WorldViewProjection);
    return OUT;
}

float3 square(float3 x) { return x * x; }

// level of the mip map for a texture with 512 x 1024 pixels
float mip_level(float2 uv)
{
    float2 pixel = uv * float2(512.0f, 1024.0f);
    float2 dx = ddx(pixel);
    float2 dy = ddy(pixel);
    float2 size = dx * dx + dy * dy;
    return clamp(log2(max(size.x, size.y)) * 0.5f, 0.0f, 14.0f);
}

float4 ps_textured(VS_OUTPUT IN) : SV_TARGET
{
    // the glow gets weaker to the left and right end and from row to row
    float glow = saturate(adboardflashuv.x * 4.0f * (1.0f - abs(IN.uv.z - 0.5f) * 2.0f));
    glow = frac(IN.uv.w) * glow;
    glow = glow * glow * adboard_ledgroundglow.y;

    float3 color = diffuseTexture.SampleBias(Sampler_LinearWrap, IN.uv.xy, adboard_ledgroundglow.x - mip_level(IN.uv.xy)).xyz;
    float3 albedo = color * color * env_mtl_brightness;
    float4 result;
    result.xyz = square(glow * (albedo * adboard_fade.x * adboard_fade.y));
    result.w = 0.0f;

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
    float3 color = diffuseTexture.SampleBias(Sampler_LinearWrap, IN.uv.xy, adboard_ledgroundglow.x - mip_level(IN.uv.xy)).xyz;
    color = color * color * adboard_fade.x * adboard_fade.y;

    float edge = saturate((1.0f - abs(IN.uv.z * 0.5f - 0.5f) * 2.0f) * 8.0f);
    float row = frac(IN.uv.w);
    float glow = saturate(lerp(row, row * edge, 0.7f));
    glow = glow * glow * adboard_ledgroundglow.y;
    return float4(square(color * glow), 0.0f);
}

technique textured
{
    pass P0
    {
        AlphaBlendEnable = true;
        SrcBlend = One;
        DestBlend = One;
        ColorWriteEnable = 7;
        ZEnable = true;
        ZWriteEnable = false;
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
        SrcBlend = One;
        DestBlend = One;
        ColorWriteEnable = 7;
        ZEnable = true;
        ZWriteEnable = false;
        CullMode = CW;
        VertexShader = compile vs_5_0 vs_main();
        PixelShader = compile ps_5_0 ps_pbr();
    }
}
