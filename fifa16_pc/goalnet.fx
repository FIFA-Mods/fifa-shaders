// goalnet.fx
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
    MaxAnisotropy = 8;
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

float lgtMap_useDynamicEncoding : global = 1.0f;

Texture2DArray coverageMap;

float4 PixelOutputConstants = { 1.0f, 1.0f, 1.0f, 1.0f };

cbuffer NetsCBuffer
{
    float4 SunColor;
    float4 ShadowColor;
    float4 NetExposure;
    float3 NetPosition;
    float PixelScale;
    float PixelRadius = 0.5f;
    float env_mtl_alphamultiplier = 1.0f;
};

Texture2D NetTexture;
Texture2D NetBorderTexture;
Texture2D BackGroundRopeTexture;
Texture2D ColorTexture;

float4x4 ViewProjection : ViewProjection;
float metallic = 0.0f;
float roughness = 1.0f;
float min_roughness = 0.0f;
float specular = 1.0f;
float bumpiness = 1.0f;
float aoScale = 1.0f;
float fakeAOScale = 1.0f;
float4 primeSpecColor;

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

struct VS_INPUT
{
    float3 position : POSITION0;
    float2 uv : TEXCOORD0;
    float2 uvBorder : TEXCOORD1;
};

struct VS_OUTPUT
{
    float2 uv : TEXCOORD0;
    float2 uvBorder : TEXCOORD1;
    float4 worldPos : TEXCOORD2;
    float4 screenPos : TEXCOORD3;
    float4 position : SV_POSITION;
};

struct PS_INPUT
{
    centroid float2 uv : TEXCOORD0;
    centroid float2 uvBorder : TEXCOORD1;
    float4 worldPos : TEXCOORD2;
    float4 screenPos : TEXCOORD3;
    float4 position : SV_POSITION;
    bool isFrontFace : SV_ISFRONTFACE;
};

struct VS_INPUT_ROPE
{
    float3 position : POSITION0;
    float3 normal : NORMAL0;
    float2 uv : TEXCOORD0;
    float2 uvBorder : TEXCOORD1;
};

struct VS_OUTPUT_ROPE
{
    float2 uv : TEXCOORD0;
    float4 worldPos : TEXCOORD2;
    float4 screenPos : TEXCOORD3;
    centroid float alpha : TEXCOORD4;
    float3 normal : TEXCOORD5;
    float4 position : SV_POSITION;
};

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

// point on the ground in the direction of the light as position in the map, the map is 14000 units wide
float2 ground_uv(float3 worldPos, float3 dir)
{
    float2 ground = -worldPos.y / dir.y * dir.zx + worldPos.zx;
    return ground / 14000.0f + 0.5f;
}

VS_OUTPUT vs_main(VS_INPUT IN)
{
    VS_OUTPUT OUT;
    OUT.uv = IN.uv;
    OUT.uvBorder = IN.uvBorder;
    float4 pos = float4(IN.position, 1.0f);
    OUT.worldPos = pos;
    OUT.position = mul(pos, ViewProjection);
    OUT.screenPos = OUT.position;
    return OUT;
}

float4 ps_net(PS_INPUT IN) : SV_TARGET
{
    float4 border = NetBorderTexture.Sample(Sampler_AnisoWrap, IN.uvBorder);
    border.xyz *= border.xyz;
    float4 net = NetTexture.Sample(Sampler_AnisoWrap, IN.uv * float2(50.0f, 18.0f));
    net.xyz *= net.xyz;
    float4 color = (1.0f - border.w) * net + border.w * border;
    clip(color.w - 50.0f / 255.0f);

    // the normal points away from the middle of the net
    float3 n = normalize(IN.worldPos.xyz - NetPosition);
    n = IN.isFrontFace ? -n : n;
    float3 ambient = sh_ambient(n);
    // sun with the shadow of the stadium
    float shadow = coverageMap.Sample(Sampler_LinearClamp, float3(ground_uv(IN.worldPos.xyz, sun_direction.xyz), 1.0f)).w;
    shadow *= shadow;
    shadow *= shadow;
    float3 l = normalize(-sun_direction.xyz);
    float NdotL = saturate(l.y);
    float3 sun = sun_direction.w * sun_color.xyz * sun_color.w * NdotL;
    float3 netColor = ColorTexture.Sample(Sampler_LinearWrap, IN.uv).xyz;
    float3 albedo = color.xyz * (netColor * netColor) * NetExposure.x;
    float4 result;
    result.w = color.w * env_mtl_alphamultiplier;
    result.xyz = albedo * (sun * shadow + ambient);

    // debug views, the bits select what is visible
    if (debug & 1)
    {
        result.xyz = 0.0f;
        if (debug & 4) result.xyz += sun * shadow;
        if (debug & 16) result.xyz += ambient;
        if (debug & 2) result.xyz *= albedo;
        if (debug == 3)
            result.xyz = albedo;
    }
    return result;
}

// ropes get wider and more transparent when they would be thinner than a pixel
VS_OUTPUT_ROPE vs_rope(VS_INPUT_ROPE IN)
{
    VS_OUTPUT_ROPE OUT;
    OUT.uv = IN.uv;
    float depth = mul(float4(IN.position, 1.0f), ViewProjection).z;
    float radius = max(depth * PixelScale, PixelRadius);
    float4 pos = float4(IN.position + radius * IN.normal, 1.0f);
    OUT.alpha = PixelRadius / radius;
    OUT.worldPos = pos;
    OUT.position = mul(pos, ViewProjection);
    OUT.screenPos = OUT.position;
    OUT.normal = IN.normal;
    return OUT;
}

float4 ps_rope(VS_OUTPUT_ROPE IN) : SV_TARGET
{
    float4 rope = BackGroundRopeTexture.Sample(Sampler_LinearWrap, IN.uv);
    clip(rope.w - 50.0f / 255.0f);
    float3 albedo = rope.xyz * rope.xyz * NetExposure.x;
    // sun with the shadow of the stadium
    float shadow = coverageMap.Sample(Sampler_LinearClamp, float3(ground_uv(IN.worldPos.xyz, coveragemap_param_0.xyz), 1.0f)).w;
    shadow *= shadow;
    shadow *= shadow;
    float3 l = normalize(-sun_direction.xyz);
    float NdotL = saturate(dot(l, IN.normal));
    float3 sun = sun_direction.w * sun_color.xyz * sun_color.w * NdotL;
    float3 ambient = sh_ambient(IN.normal);
    float4 result;
    result.w = IN.alpha * env_mtl_alphamultiplier;
    result.xyz = albedo * (sun * shadow + ambient);

    // debug views, the bits select what is visible
    if (debug & 1)
    {
        result.xyz = 0.0f;
        if (debug & 4) result.xyz += sun * shadow;
        if (debug & 16) result.xyz += ambient;
        if (debug & 2) result.xyz *= albedo;
        if (debug == 3)
            result.xyz = albedo;
    }
    return result;
}

technique animatenet_pbr
{
    pass p0
    {
        AlphaBlendEnable = true;
        SrcBlend = SrcAlpha;
        DestBlend = InvSrcAlpha;
        ColorWriteEnable = 7;
        ZEnable = true;
        ZWriteEnable = true;
        CullMode = None;
        VertexShader = compile vs_5_0 vs_main();
        PixelShader = compile ps_5_0 ps_net();
    }
}

technique goalnetropes_pbr
{
    pass p0
    {
        AlphaBlendEnable = true;
        SrcBlend = SrcAlpha;
        DestBlend = InvSrcAlpha;
        ColorWriteEnable = 7;
        ZEnable = true;
        ZWriteEnable = true;
        CullMode = None;
        VertexShader = compile vs_5_0 vs_rope();
        PixelShader = compile ps_5_0 ps_rope();
    }
}
