// jacket.fx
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

cbuffer CharacterPerFrame
{
    float4x4 LightViewProj1;
    float4 jersey_wrinkle_blend_weights;
    float4 jersey_wrinkle_blend_weight_sub;
    float4 shorts_wrinkle_blend_weights;
    float4 shorts_wrinkle_blend_weight_sub;
    float4 eyeUV;
    float4 head_wrinkle_blend0 = { 0.2f, 0.2f, 0.2f, 0.2f };
    float4 head_wrinkle_blend1 = { 0.2f, 0.2f, 0.2f, 0.2f };
    float4 head_wrinkle_blend2 = { 0.2f, 0.2f, 0.2f, 0.2f };
    float4 FadeColor;
    float4 offsetsize = { 0.0f, 0.0f, 1.0f, 1.0f };
    float4 DirtIntensityBody = { 0.0f, 0.0f, 0.0f, 0.0f };
    float4 DirtIntensityFoot = { 0.0f, 0.0f, 0.0f, 0.0f };
    float4 jerseyPullDisplacement = { 0.0f, 0.0f, 0.0f, 0.0f };
    float3 facePos;
    float Transparency;
    float jersey_wrinkle_map_selector = 3.0f;
    float shorts_wrinkle_map_selector = 3.0f;
    float jerseyPullIndex;
    float WetAmount;
    int selfShadowEnable;
    uint playerIndex;
    int isOnBench = 0;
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
float4 customColorPri : global = { 1.0f, 0.0f, 0.0f, 1.0f };
float4 customColorSec : global = { 0.0f, 1.0f, 0.0f, 1.0f };
float4 customColorTer : global = { 0.0f, 0.0f, 1.0f, 1.0f };

Texture2DArray dirtMapArray;

float4 player_dirtColorDirt : global = { 0.374f, 0.272f, 0.155f, 1.0f };
float4 player_dirtColorGrass : global = { 0.504f, 0.493f, 0.232f, 1.0f };
float player_dirtColorOffset : global = 0.0f;

Texture2D dirtMaskTexture;
Texture2D diffuseTexture;
Texture2D coeffMap;
Texture2D normalMap;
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

TextureCube envDiffuseTexture;
TextureCube cubicEnvMap;
TextureCube envSpecTexture;
Texture2D tex_decalmap;
Texture2D numberTens;
Texture2D numberUnits;
Texture2DArray weavePatternNormalMap;
Texture2DArray weavePatternAOMap;
Texture2D occlusionMap_dry;
Texture2D occlusionMap_wet;

float lgtMap_useDynamicEncoding : global = 1.0f;

Texture2DArray coverageMap;
Texture2D wrinkleMap;

float4 PixelOutputConstants = { 1.0f, 1.0f, 1.0f, 1.0f };

Texture2D SkinningTexture;

float2 fresnelCore_KeyEnv = { 0.3f, 0.1f };
float2 diffuseSpecTextureBias = { 2.0f, -2.0f };
float specReflBias = 0.5f;
float2 ambientMinDifSpec = { 0.25f, 0.5f };
float2 specCubeMAdd;
float2 specCubeFresnelMAdd;
float fresnelBias;

cbuffer DebugData
{
    float4 clothColor = { 1.0f, 1.0f, 1.0f, 1.0f };
};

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

float weaveBumpiness = 0.3f;
float albedoScale = 1.0f;
float backFaceFade = 0.2f;
float perturb_scale = 1.0f;
float perturb_diffuse = 0.002f;
float perturb_crest = 0.002f;
float perturb_name = 0.002f;
float perturb_numbers = 0.002f;

struct VS_INPUT
{
    float3 position : POSITION0;
    float4 normal : NORMAL0;
    float4 tangent : TANGENT0;
    float2 uv : TEXCOORD0;
    uint4 blendIndices : BLENDINDICES0;
    float4 blendWeight : BLENDWEIGHT0;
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

// SkinningTexture has one line per player and three texels per bone
float4x3 bone_matrix(uint bone)
{
    float3x4 m;
    m[0] = SkinningTexture.Load(int3(bone * 3, playerIndex, 0));
    m[1] = SkinningTexture.Load(int3(bone * 3 + 1, playerIndex, 0));
    m[2] = SkinningTexture.Load(int3(bone * 3 + 2, playerIndex, 0));
    return transpose(m);
}

float4x3 skin_matrix(uint4 index, float4 weight)
{
    float4x3 m = bone_matrix(index.x) * weight.x + bone_matrix(index.y) * weight.y
               + bone_matrix(index.z) * weight.z + bone_matrix(index.w) * weight.w;
    return m / (weight.x + weight.y + weight.z + weight.w);
}

VS_OUTPUT vs_main(VS_INPUT IN)
{
    VS_OUTPUT OUT;
    float4x3 m = skin_matrix(IN.blendIndices, IN.blendWeight);
    float3 position = mul(float4(IN.position, 1.0f), m);
    float3 normal = mul(IN.normal.xyz, (float3x3)m);
    float3 tangent = mul(IN.tangent.xyz, (float3x3)m);

    OUT.normal = normal;
    OUT.view = normalize(EyePt.xyz - position);
    float4 pos = float4(position, 1.0f);
    OUT.worldPos = pos;
    OUT.uv = IN.uv;
    OUT.tangent = tangent;
    OUT.binormal = cross(normal, tangent);
    // offsetsize: place of this player in the shadow map
    float4 shadowPos = mul(pos, LightViewProj1);
    OUT.shadowPos.xy = (shadowPos.xy * float2(0.5f, -0.5f) + 0.5f) * offsetsize.zw + offsetsize.xy;
    OUT.shadowPos.z = shadowPos.z;
    OUT.shadowPos.w = 1.0f;
    OUT.position = mul(pos, WorldViewProjection);
    return OUT;
}

struct VS_INPUT_SILHOUETTE
{
    float3 position : POSITION0;
    uint4 blendIndices : BLENDINDICES0;
    float4 blendWeight : BLENDWEIGHT0;
};

float4 vs_silhouette(VS_INPUT_SILHOUETTE IN) : SV_POSITION
{
    float3 position = mul(float4(IN.position, 1.0f), skin_matrix(IN.blendIndices, IN.blendWeight));
    return mul(float4(position, 1.0f), WorldViewProjection);
}

float4 vs_silhouette_unskinned(float3 position : POSITION0) : SV_POSITION
{
    return mul(float4(position, 1.0f), WorldViewProjection);
}

float4 ps_silhouette() : SV_TARGET
{
    return 1.0f;
}

// simulated cloth: the vertices are already in world space
struct VS_INPUT_CLOTH
{
    float3 position : POSITION0;
    float4 normal : NORMAL0;
    float4 tangent : TANGENT0;
    float2 uv : TEXCOORD0;
};

VS_OUTPUT vs_cloth(VS_INPUT_CLOTH IN)
{
    VS_OUTPUT OUT;
    OUT.normal = IN.normal.xyz;
    OUT.view = normalize(EyePt.xyz - IN.position);
    float4 pos = float4(IN.position, 1.0f);
    OUT.worldPos = pos;
    OUT.uv = IN.uv;
    OUT.tangent = IN.tangent.xyz;
    OUT.binormal = cross(IN.normal.xyz, IN.tangent.xyz);
    float4 shadowPos = mul(pos, LightViewProj1);
    OUT.shadowPos.xy = (shadowPos.xy * float2(0.5f, -0.5f) + 0.5f) * offsetsize.zw + offsetsize.xy;
    OUT.shadowPos.z = shadowPos.z;
    OUT.shadowPos.w = 1.0f;
    OUT.position = mul(pos, WorldViewProjection);
    return OUT;
}

struct VS_INPUT_DEBUG
{
    float3 position : POSITION0;
    float4 normal : NORMAL0;
};

struct VS_OUTPUT_DEBUG
{
    float3 normal : TEXCOORD0;
    float3 view : TEXCOORD1;
    float4 worldPos : TEXCOORD2;
    float3 tangent : TEXCOORD3;
    float3 binormal : TEXCOORD4;
    float4 shadowPos : TEXCOORD5;
    float4 position : SV_POSITION;
};

struct PS_INPUT_DEBUG
{
    float3 normal : TEXCOORD0;
    float3 view : TEXCOORD1;
    float4 worldPos : TEXCOORD2;
    float3 tangent : TEXCOORD3;
    float3 binormal : TEXCOORD4;
    float4 shadowPos : TEXCOORD5;
    float4 position : SV_POSITION;
    bool isFrontFace : SV_IsFrontFace;
};

VS_OUTPUT_DEBUG vs_cloth_debug(VS_INPUT_DEBUG IN)
{
    VS_OUTPUT_DEBUG OUT;
    float3 normal = IN.normal.xyz;
    OUT.normal = normal;
    OUT.view = normalize(EyePt.xyz - IN.position);
    float4 pos = float4(IN.position, 1.0f);
    OUT.worldPos = pos;
    OUT.tangent = normalize(cross(float3(0.0f, -1.0f, 0.0f), normal));
    OUT.binormal = cross(normal, OUT.tangent);
    float4 shadowPos = mul(pos, LightViewProj1);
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

// diffuse light of a rough surface (Oren-Nayar)
float oren_nayar(float3 n, float3 v, float3 l, float rough)
{
    float s2 = rough * rough;
    float2 ab = float2(1.0f, 0.0f) + float2(-0.5f, 0.45f) * (s2 / (s2 + float2(0.33f, 0.09f)));
    float2 c = saturate(float2(dot(l, n), dot(n, v)));
    float2 s = 1.0f - c * c;
    float sines = sqrt(s.x * s.y);
    float3 lightDir = normalize(l - c.x * n);
    float3 viewDir = normalize(v - c.y * n);
    return ab.x + ab.y * (saturate(dot(lightDir, viewDir)) * sines / max(max(c.x, c.y), 0.0001f));
}

#define SHADOW_MAP_SIZE 2048.0f

// 1 = lit. 3 x 3 samples with bilinear filter, the depth of each sample follows the slope of the surface
float self_shadow(float3 pos, float strength)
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
    return lit * strength / 9.0f;
}

// 1 = lit, shadow of the stadium on the bench
float bench_shadow(float3 worldPos)
{
    float4 p = mul(float4(worldPos, 1.0f), shadowMapLightViewProj);
    p.xyz /= p.w;
    float2 uv = p.xy * float2(0.5f, -0.5f) + 0.5f;
    float depth = stadiumShadowMap.Sample(Sampler_PointWrap, uv).x;
    return depth > max(p.z, 0.0f) ? 1.0f : 0.0f;
}

float3 shade(VS_OUTPUT IN)
{
    // material: x = roughness, y = specular, z = ambient occlusion, w = metallic
    float4 coeff = coeffMap.SampleBias(Sampler_AnisoWrap, IN.uv, 0.0f);
    float3 material = float3(roughness * coeff.x, specular * coeff.y, metallic * coeff.w);

    float3 bump;
    bump.xy = (wrinkleMap.Sample(Sampler_LinearClamp, IN.uv).xy * 2.0f - 1.0f) * bumpiness;
    bump.z = 1.0f;
    bump = normalize(bump);
    float3 color = diffuseTexture.Sample(Sampler_LinearWrap, IN.uv + -bump.xy * perturb_diffuse * perturb_scale).xyz;
    // the texture contains the amounts of the three colours
    float3 albedo = mul(color * color, float3x3(customColorPri.xyz, customColorSec.xyz, customColorTer.xyz)) * albedoScale;
    float3 n = normalize(mul(bump, float3x3(IN.tangent, IN.binormal, IN.normal)));
    float rough = saturate(material.x + 0.375f);
    float spec = saturate(material.y - 0.15f);
    rough = max(rough, 0.01f);

    float3 sun = sun_color.xyz * sun_color.w;
    float height = IN.worldPos.y * 0.005f;

    // shadows: the stadium map covers 14000 x 14000 units around the centre
    float shadow = square(square(coverageMap.Sample(Sampler_LinearClamp, float3(IN.worldPos.zx / 14000.0f + 0.5f, 1.0f)).w));
    float selfShadow = 1.0f;
    [branch] if (selfShadowEnable)
        selfShadow = self_shadow(IN.shadowPos.xyz, 1.0f);
    shadow *= selfShadow;
    float benchShadow = 1.0f;
    [branch] if (isOnBench)
        benchShadow = bench_shadow(IN.worldPos.xyz);
    shadow *= benchShadow;

    // ambient occlusion: texture, bench, darker near the ground where the surface points down
    float ao = coeff.z * lerp(benchplayerShadowAO, 1.0f, benchShadow);
    float down = 1.0f - max(-IN.normal.y, 0.0f);
    float open = min(lerp(down, 1.0f, min(height, 1.0f)), 1.0f);
    ao *= saturate(1.0f - (1.0f - open) * fakeAOScale);
    ao = pow(abs(ao), aoScale);

    float3 v = normalize(IN.view);
    float3 l = normalize(-sun_direction.xyz);
    float3 r = normalize(reflect(-v, n));
    float3 h = normalize(l + v);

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
    float3 f0 = lerp(0.16f * spec * spec, albedo, material.z);
    float f90 = saturate(dot(f0, 0.33f) * 50.0f);
    float f = 1.0f - LdotH;
    f = f * square(f * f);
    float3 fresnel = f0 + (f90 - f0) * f;

    float3 diffuseLight = sun * oren_nayar(n, v, l, rough) * NdotL;
    float3 specularLight = sun * distribution * shadowing;
    float diffuseAmount = max(1.0f - material.z, 0.0f);
    diffuseLight *= diffuseAmount;
    ambient *= diffuseAmount;
    diffuseLight *= shadow;
    specularLight *= shadow;
    float3 ambientLight = ambient * ao;
    reflection *= ao;
    specularLight *= fresnel;

    float3 direct = albedo * diffuseLight + specularLight;
    float3 indirect = albedo * ambientLight + reflection * f0;
    float3 result = direct + indirect;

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
    return float4(shade(IN), 0.0f);
}

float4 ps_fade(VS_OUTPUT IN) : SV_TARGET
{
    float3 color = shade(IN);
    return float4(lerp(color, FadeColor.xyz, FadeColor.w), Transparency);
}

// simple cloth with the lighting of FIFA 14, to look at the simulation
float4 ps_cloth_debug(PS_INPUT_DEBUG IN) : SV_TARGET
{
    float3 n = normalize(IN.normal);
    float3 l = normalize(-keyLgt_param_0.xyz);
    float envScale = envLgt_param_0.w * mtl_param_2.z;

    // light on the ground at the point where the line in the direction coveragemap_param_0 hits it
    float2 ground = -IN.worldPos.y / coveragemap_param_0.y * coveragemap_param_0.zx + IN.worldPos.zx;
    float3 coverage = coverageMap.Sample(Sampler_LinearClamp, float3(ground / 14000.0f + 0.5f, 1.0f)).xyz;
    coverage = min(coverage * coverage * 2.0f, 1.0f);
    float shadow = pow(dot(0.33f, coverage), coveragemap_param_1.x);
    float selfShadow = 1.0f;
    [branch] if (selfShadowEnable)
        selfShadow = self_shadow(IN.shadowPos.xyz, shadow_param_0.w);
    shadow *= selfShadow;

    float key = saturate(dot(n, l)) * shadow;
    key *= lerp(ambientMinDifSpec.x, 1.0f, mtl_param_2.z);

    float4 envTexture = envDiffuseTexture.Sample(Sampler_LinearClamp, n);
    float3 env = envTexture.xyz / envTexture.w;
    env = env * env + envLgt_param_1.y;
    env = lerp(env, dot(env, float3(0.299f, 0.587f, 0.114f)), envLgt_param_1.x);
    env *= 1.0f - saturate(-n.y) * saturate((IN.worldPos.y - envLgt_param_1.w) / envLgt_param_1.w);
    env *= envScale;

    float3 color = keyLgt_param_1.xyz * keyLgt_param_1.w * key + env;
    color *= clothColor.xyz;
    if (IN.isFrontFace)
        color *= 0.1f;
    return float4(color, 0.0f);
}

technique basic_pbr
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

technique silhouette
{
    pass P0
    {
        AlphaBlendEnable = false;
        ZEnable = true;
        ZWriteEnable = true;
        CullMode = CW;
        VertexShader = compile vs_5_0 vs_silhouette();
        PixelShader = compile ps_5_0 ps_silhouette();
    }
}

technique silhouette_unskinned
{
    pass P0
    {
        AlphaBlendEnable = false;
        ZEnable = true;
        ZWriteEnable = true;
        CullMode = CW;
        VertexShader = compile vs_5_0 vs_silhouette_unskinned();
        PixelShader = compile ps_5_0 ps_silhouette();
    }
}

technique fade
{
    pass P0
    {
        AlphaBlendEnable = true;
        SrcBlend = SrcAlpha;
        DestBlend = InvSrcAlpha;
        ZEnable = true;
        ZWriteEnable = true;
        CullMode = CW;
        VertexShader = compile vs_5_0 vs_main();
        PixelShader = compile ps_5_0 ps_fade();
    }
}

technique simplecloth_debug
{
    pass P0
    {
        AlphaBlendEnable = false;
        ColorWriteEnable = 7;
        ZEnable = true;
        ZWriteEnable = true;
        CullMode = CW;
        VertexShader = compile vs_5_0 vs_cloth_debug();
        PixelShader = compile ps_5_0 ps_cloth_debug();
    }
}

technique simplecloth_pbr
{
    pass P0
    {
        AlphaBlendEnable = false;
        ColorWriteEnable = 7;
        ZEnable = true;
        ZWriteEnable = true;
        CullMode = CW;
        VertexShader = compile vs_5_0 vs_cloth();
        PixelShader = compile ps_5_0 ps_main();
    }
}
