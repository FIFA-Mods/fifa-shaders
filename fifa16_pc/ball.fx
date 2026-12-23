// ball.fx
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
float enableSelfShadowing : global = 0.0f;

Texture2D shadowMap;

SamplerComparisonState SHADOWMAP_SAMPLER_CMP = sampler_state
{
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = Point;
    AddressU = Clamp;
    AddressV = Clamp;
    ComparisonFunc = LessEqual;
};

SamplerComparisonState SHADOWMAP_SAMPLER_GATHERCMP = sampler_state
{
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = Point;
    AddressU = Clamp;
    AddressV = Clamp;
    ComparisonFunc = Greater;
};

cbuffer ShadowMapParams
{
    float4x4 LightViewProj1;
    float4 offsetsize = { 0.0f, 0.0f, 1.0f, 1.0f };
    int selfShadowEnable = 1;
};

Texture2D diffuseTexture;
Texture2D normalMap;
Texture2D coeffMap;
TextureCube envDiffuseTexture;
TextureCube cubicEnvMap;
TextureCube envSpecTexture;

float lgtMap_useDynamicEncoding : global = 1.0f;

Texture2DArray coverageMap;
Texture2D SkinningTexture;

float4 PixelOutputConstants = { 1.0f, 1.0f, 1.0f, 1.0f };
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
    float4 normal : NORMAL0;
    float4 tangent : TANGENT0;
    float2 uv : TEXCOORD0;
};

struct VS_OUTPUT
{
    float3 normal : TEXCOORD0;
    float3 view : TEXCOORD1;
    float4 worldPos : TEXCOORD2;
    float2 uv : TEXCOORD3;
    float3 tangent : TEXCOORD4;
    float3 binormal : TEXCOORD5;
    float4 shadowPos : TEXCOORD6;
    float4 position : SV_POSITION;
};

VS_OUTPUT vs_main(VS_INPUT IN)
{
    VS_OUTPUT OUT;
    float4 pos = float4(IN.position, 1.0f);
    float3 normal = mul(IN.normal.xyz, (float3x3)World);
    float4 worldPos = mul(pos, World);
    float3 tangent = mul(IN.tangent.xyz, (float3x3)World);
    OUT.normal = normal;
    OUT.view = normalize(EyePt.xyz - worldPos.xyz);
    OUT.worldPos = worldPos;
    OUT.uv = IN.uv;
    OUT.tangent = tangent;
    OUT.binormal = cross(normal, tangent);
    // offsetsize: place in the shadow map
    float4 shadowPos = mul(float4(worldPos.xyz, 1.0f), LightViewProj1);
    OUT.shadowPos.xy = (shadowPos.xy * float2(0.5f, -0.5f) + 0.5f) * offsetsize.zw + offsetsize.xy;
    OUT.shadowPos.z = shadowPos.z;
    OUT.shadowPos.w = 1.0f;
    OUT.position = mul(pos, WorldViewProjection);
    return OUT;
}

float square(float x) { return x * x; }

// ambient light from the direction n, band = cosine lobe divided by pi
float3 sh_ambient(float3 n)
{
    static const float band[9] = { 1.0f, 2.0f / 3.0f, 2.0f / 3.0f, 2.0f / 3.0f, 0.25f, 0.25f, 0.25f, 0.25f, 0.25f };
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
    float3 light = 0.0f;
    for (int i = 0; i < 9; i++)
    {
        float3 c = float3(in_sh_data[0].r[i], in_sh_data[0].g[i], in_sh_data[0].b[i]);
        light.x += c.x * basis[i] * band[i];
        light.y += c.y * basis[i] * band[i];
        light.z += c.z * basis[i] * band[i];
    }
    return light;
}

// hides the seams between the faces of a blurred cube map
float3 fix_cube_lookup(float3 v, float cubeSize, float lod)
{
    float scale = 1.0f - exp2(lod) / cubeSize;
    float m = max(max(abs(v.x), abs(v.y)), abs(v.z));
    if (abs(v.x) != m) v.x *= scale;
    if (abs(v.y) != m) v.y *= scale;
    if (abs(v.z) != m) v.z *= scale;
    return v;
}

// Smith shadowing for one direction
float smith(float cosine, float a2)
{
    return 2.0f / (1.0f + sqrt(1.0f + a2 * (1.0f - cosine * cosine) / (cosine * cosine)));
}

// GGX distribution
float ggx(float NdotH, float a2)
{
    float d = max((NdotH * a2 - NdotH) * NdotH + 1.0f, 0.005f);
    return a2 / (d * d);
}

#define SHADOW_MAP_SIZE 2048.0f

// 1 = lit. 3 x 3 samples with bilinear filter, the depth of each sample follows the slope of the surface
float self_shadow(float3 pos)
{
    float3 dx = ddx(pos);
    float3 dy = ddy(pos);
    float scale = 1.0f / max(dx.x * dy.y - dx.y * dy.x, 0.00001f);
    float2 slope = scale * float2(dx.z * dy.y - dx.y * dy.z, dx.x * dy.z - dx.z * dy.x);
    float lit = 0.0f;
    for (int y = -1; y <= 1; y++)
    {
        for (int x = -1; x <= 1; x++)
        {
            float2 offset = float2(x, y) / SHADOW_MAP_SIZE;
            float depth = pos.z + slope.x * offset.x + slope.y * offset.y;
            float2 texel = (pos.xy + offset) * SHADOW_MAP_SIZE;
            float4 s = shadowMap.GatherCmp(SHADOWMAP_SAMPLER_GATHERCMP, floor(texel + 1.0f) / SHADOW_MAP_SIZE, depth);
            float2 f = frac(texel);
            float2 rows = lerp(s.wx, s.zy, f.x);
            lit += 1.0f - lerp(rows.x, rows.y, f.y);
        }
    }
    return lit / 9.0f;
}

float3 shade(VS_OUTPUT IN)
{
    float3 bump;
    bump.xy = (normalMap.Sample(Sampler_LinearWrap, IN.uv).xy * 2.0f - 1.0f) * bumpiness;
    bump.z = 1.0f;
    float3 n = normalize(mul(normalize(bump), float3x3(IN.tangent, IN.binormal, IN.normal)));
    float3 color = diffuseTexture.Sample(Sampler_LinearWrap, IN.uv).xyz;
    float3 albedo = color * color;
    // material: x = roughness, y = specular, w = metallic
    float3 material = float3(roughness, specular, metallic) * coeffMap.Sample(Sampler_LinearWrap, IN.uv).xyw;
    float rough = max(material.x, 0.01f);

    float3 sun = sun_color.xyz * sun_color.w;

    // shadows: the stadium map covers 14000 x 14000 units around the centre
    float shadow = square(square(coverageMap.Sample(Sampler_LinearClamp, float3(IN.worldPos.zx / 14000.0f + 0.5f, 1.0f)).w));
    float selfShadow = 1.0f;
    [branch] if (selfShadowEnable)
        selfShadow = self_shadow(IN.shadowPos.xyz);
    shadow *= selfShadow;
    float ao = coeffMap.SampleBias(Sampler_AnisoWrap, IN.uv, 0.0f).z;
    ao = ao == 1.0f ? ao * aoScale : pow(abs(ao), aoScale);

    float3 v = normalize(IN.view);
    float3 l = normalize(-sun_direction.xyz);
    float3 r = normalize(reflect(-v, n));
    float3 h = normalize(l + v);
    rough = min(rough, 1.0f);

    float3 ambient = sh_ambient(n);
    float lod = sqrt(rough) * 4.0f;
    float3 reflection = INDIRECT_SPECULAR_TEXTURE.SampleLevel(INDIRECT_SPECULAR_SAMPLER, fix_cube_lookup(r, 512.0f, lod), lod).xyz;

    // sun: GGX distribution, Smith shadowing, Schlick fresnel
    float NdotV = abs(dot(n, v)) + 0.00001f;
    float NdotL = max(dot(l, n), 0.0f);
    float LdotH = max(dot(l, h), 0.0f);
    float NdotH = max(dot(n, h), 0.0f);
    float a2 = square(rough * rough);
    float distribution = ggx(NdotH, a2);
    float shadowing = smith(NdotL, a2) * smith(NdotV, a2) / (4.0f * NdotV);
    float3 f0 = lerp(0.16f * material.y * material.y, albedo, material.z);
    float f90 = saturate(dot(f0, 0.33f) * 50.0f);
    float f = 1.0f - LdotH;
    f = square(f * f) * f;
    float3 fresnel = f0 + (f90 - f0) * f;

    float3 diffuseLight = sun * NdotL;
    float3 specularLight = sun * distribution * shadowing;
    float diffuseAmount = max(1.0f - material.z, 0.0f);
    diffuseLight *= diffuseAmount;
    ambient *= diffuseAmount;
    diffuseLight *= shadow;
    specularLight *= shadow;
    float3 ambientLight = ambient * ao;
    reflection *= ao;
    specularLight *= fresnel;

    float3 result = (albedo * diffuseLight + specularLight) + (albedo * ambientLight + reflection * f0);

    // debug views, the bits select what is visible
    if (debug & 1)
    {
        if (debug == 3)
            result = albedo;
        else
        {
            float3 diffusePart = 0.0f;
            float3 specularPart = 0.0f;
            if (debug & 4) diffusePart += diffuseLight;
            if (debug & 16) diffusePart += ambient * ao;
            if (debug & 8) specularPart += specularLight;
            if (debug & 32) specularPart += reflection * f0;
            if (debug & 2) diffusePart *= albedo;
            result = diffusePart + specularPart;
        }
    }
    return result;
}

float4 ps_main(VS_OUTPUT IN) : SV_TARGET
{
    return float4(shade(IN), 1.0f);
}

technique basic_unskinned_pbl
{
    pass P0
    {
        AlphaBlendEnable = false;
        SrcBlend = SrcAlpha;
        DestBlend = InvSrcAlpha;
        ZEnable = true;
        ZWriteEnable = true;
        CullMode = CW;
        VertexShader = compile vs_5_0 vs_main();
        PixelShader = compile ps_5_0 ps_main();
    }
}
