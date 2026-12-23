// face.fx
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
float wrinkle_amplifier : global = 1.0f;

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
Texture2D wrinkleMask;

float4 PixelOutputConstants = { 1.0f, 1.0f, 1.0f, 1.0f };

Texture2D SkinningTexture;

float2 fresnelCore_KeyEnv = { 0.3f, 0.1f };
float2 diffuseSpecTextureBias = { 2.0f, -2.0f };
float specReflBias = 0.5f;
float2 ambientMinDifSpec = { 0.25f, 0.5f };
float2 specCubeMAdd;
float2 specCubeFresnelMAdd;
float fresnelBias;

Texture2D skin_brdf;

float3 sssNormalFact = { 1.0f, 0.5f, 0.45f };
float4 sssColor = { 0.2f, 0.08f, 0.05f, 0.0f };
float3 sssInvCurvatureMAdd = { 5.8f, 3.0f, 6.0f };
float sssScatter = 0.2f;
float sssIndirectScatter = 0.2f;
float sssIntensity = 1.0f;
float sssUseTexture = 0.0f;

Texture2D diffuseTexture1;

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

float4 debugMode = { 0.0f, 0.0f, 0.0f, 0.0f };
float4 skinIndirectSSScolor = { 0.996f, 0.768f, 0.69f, 1.0f };
float skinIndirectSSS = 1.0f;
float skinIndirectSSSnormalSoft = 0.2f;

Texture2D specularScaleMap;

struct VS_INPUT
{
    float3 position : POSITION0;
    float4 normal : NORMAL0;
    float4 tangent : TANGENT0;
    float2 uv : TEXCOORD0;
    uint4 blendIndices : BLENDINDICES0;
    uint4 blendIndices2 : BLENDINDICES1;
    float4 blendWeight : BLENDWEIGHT0;
    float4 blendWeight2 : BLENDWEIGHT1;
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

// six bones per vertex
float4x3 skin_matrix(uint4 index, float4 weight, uint4 index2, float4 weight2)
{
    return bone_matrix(index.x) * weight.x + bone_matrix(index.y) * weight.y
         + bone_matrix(index.z) * weight.z + bone_matrix(index.w) * weight.w
         + bone_matrix(index2.x) * weight2.x + bone_matrix(index2.y) * weight2.y;
}

VS_OUTPUT vs_main(VS_INPUT IN)
{
    VS_OUTPUT OUT;
    float4x3 m = skin_matrix(IN.blendIndices, IN.blendWeight, IN.blendIndices2, IN.blendWeight2);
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

// vertices in world space, already animated by the game
struct VS_INPUT_RECALC
{
    float3 position : POSITION0;
    float4 normal : NORMAL0;
    float4 tangent : TANGENT0;
    float2 uv : TEXCOORD0;
};

VS_OUTPUT vs_recalc(VS_INPUT_RECALC IN)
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

struct VS_INPUT_SILHOUETTE
{
    float3 position : POSITION0;
    uint4 blendIndices : BLENDINDICES0;
    uint4 blendIndices2 : BLENDINDICES1;
    float4 blendWeight : BLENDWEIGHT0;
    float4 blendWeight2 : BLENDWEIGHT1;
};

float4 vs_silhouette(VS_INPUT_SILHOUETTE IN) : SV_POSITION
{
    float3 position = mul(float4(IN.position, 1.0f), skin_matrix(IN.blendIndices, IN.blendWeight, IN.blendIndices2, IN.blendWeight2));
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

float square(float x) { return x * x; }
float pow5(float x) { return square(x * x) * x; }

float3 skin_band(float scatter, float band)
{
    return skin_indirect_brdf.SampleLevel(Sampler_LinearWrap, float2(min(scatter + 0.1f, 0.9f), band), 0.0f).xyz * 0.5f;
}

// Ambient light from the direction n. Skin spreads light under the surface: skin_indirect_brdf has the strength of the three
// bands (layers) for red, green and blue.
float3 sh_ambient_skin(float3 n, float scatter)
{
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
    // factors: sqrt(4 * pi / (2 * band + 1))
    int i;
    float3 c = float3(in_sh_data[0].r[0], in_sh_data[0].g[0], in_sh_data[0].b[0]);
    float3 light = c * skin_band(scatter, 0.0f) * basis[0] * 3.5449077f;
    for (i = 1; i < 4; i++)
    {
        c = float3(in_sh_data[0].r[i], in_sh_data[0].g[i], in_sh_data[0].b[i]);
        float3 k = skin_band(scatter, 1.0f);
        light.x += c.x * basis[i] * k.x * 2.0466534f;
        light.y += c.y * basis[i] * k.y * 2.0466534f;
        light.z += c.z * basis[i] * k.z * 2.0466534f;
    }
    for (i = 4; i < 9; i++)
    {
        c = float3(in_sh_data[0].r[i], in_sh_data[0].g[i], in_sh_data[0].b[i]);
        float3 k = skin_band(scatter, 2.0f);
        light.x += c.x * basis[i] * k.x * 1.58533092f;
        light.y += c.y * basis[i] * k.y * 1.58533092f;
        light.z += c.z * basis[i] * k.z * 1.58533092f;
    }
    return light;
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

// diffuse light on skin for red, green and blue: polynomial instead of the texture skin_brdf (r = curvature)
float3 skin_diffuse(float3 NdotL, float r)
{
    float3 light = NdotL * (r * float3(0.0605f, 0.2076f, 0.2243f) + float3(0.0903f, 0.1687f, 0.2436f))
                 + (r * float3(-0.021f, -0.0942f, -0.1116f) + float3(0.6896f, 0.6762f, 0.648f));
    float3 fade = saturate(r * float3(-0.111f, -0.5023f, -0.6703f) + float3(0.8177f, 0.9119f, 0.9209f));
    return light * light * light * fade + saturate(NdotL) * (1.0f - fade);
}

// position of x between low and high (0 to 1), 0 outside
float4 region_weight(float4 x, float4 low, float4 high)
{
    float4 inside = step(low, x) - step(high, x);
    return inside * ((x - low) / (high - low));
}

// Strength of the expression wrinkles. Every channel of wrinkleMask has up to three face regions, each in its own value range.
// The fourth range of x and y (7 to 8) is outside of the values of a mask.
float wrinkle_strength(float2 uv)
{
    float4 mask = wrinkleMask.Sample(Sampler_PointWrap, uv);
    float4 w0 = region_weight(mask.x, float4(0.03f, 0.36f, 0.7f, 7.0f), float4(0.34f, 0.67f, 1.05f, 8.0f));
    float4 w1 = region_weight(mask.y, float4(0.03f, 0.36f, 0.7f, 7.0f), float4(0.34f, 0.67f, 1.05f, 8.0f));
    float4 w2 = region_weight(mask.zzww, float4(0.36f, 0.7f, 0.03f, 0.36f), float4(0.67f, 1.05f, 0.34f, 0.67f));
    return (dot(head_wrinkle_blend0, w0) + dot(head_wrinkle_blend1, w1) + dot(head_wrinkle_blend2, w2)) * wrinkle_amplifier;
}

// bends the normal n in the direction of the normal base
float3 add_normal(float3 n, float3 base)
{
    return normalize(n.x * float3(base.z, base.y, -base.x) + n.y * float3(base.x, base.z, -base.y) + n.z * base);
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

// 1 = lit, shadow of the stadium on the bench
float bench_shadow(float3 worldPos)
{
    float4 p = mul(float4(worldPos, 1.0f), shadowMapLightViewProj);
    p.xyz /= p.w;
    float2 uv = p.xy * float2(0.5f, -0.5f) + 0.5f;
    float depth = stadiumShadowMap.Sample(Sampler_PointWrap, uv).x;
    return depth > max(p.z, 0.0f) ? 1.0f : 0.0f;
}

float3 tangent_normal(float2 uv, float bias)
{
    float3 n = float3(normalMap.SampleBias(Sampler_LinearClamp, uv, bias).xy * 2.0f - 1.0f, 1.0f);
    n *= bumpiness;
    n.z += 1.0f - bumpiness;
    return normalize(n);
}

float3 shade(VS_OUTPUT IN)
{
    float3 color = diffuseTexture.Sample(Sampler_LinearClamp, IN.uv).xyz;
    float3 albedo = color * color;

    // n = normal, nSoft = the same from a smaller mip level, for the light under the skin
    float3 nSoft = IN.normal;
    float3 n = IN.normal;
    [branch] if (debugMode.z < 0.5f)
    {
        float3x3 toWorld = float3x3(IN.tangent, IN.binormal, IN.normal);
        float3 soft = tangent_normal(IN.uv, 3.5f);
        float3 sharp = tangent_normal(IN.uv, 0.0f);
        float strength = wrinkle_strength(IN.uv);
        float2 wrinkle = (wrinkleMap.Sample(Sampler_LinearClamp, IN.uv).xy * 2.0f - 1.0f) * strength;
        float3 wrinkleNormal = normalize(float3(wrinkle, 1.0f));
        soft = add_normal(soft, wrinkleNormal);
        sharp = add_normal(sharp, wrinkleNormal);
        nSoft = normalize(mul(soft, toWorld));
        n = normalize(mul(sharp, toWorld));
    }

    float3 sun = sun_color.xyz * sun_color.w;

    // coeffMap: x = smoothness, y = specular, z = curvature (inverted); specularScaleMap: x = specular, z = ambient occlusion
    float3 coeff = coeffMap.SampleBias(Sampler_LinearClamp, IN.uv, diffuseSpecTextureBias.y).xyz;
    coeff.xz = 1.0f - coeff.xz;
    float curvature = coeff.z;
    float spec = coeff.y * specular;
    float2 scale = specularScaleMap.Sample(Sampler_LinearClamp, IN.uv).xz;
    spec *= scale.x;
    float occlusion = pow(abs(scale.y), aoScale);
    float rough = max(roughness * coeff.x + min_roughness, 0.045f);
    float height = IN.worldPos.y * 0.005f;

    // shadows: the stadium map covers 14000 x 14000 units around the centre
    float shadow = square(square(coverageMap.Sample(Sampler_LinearClamp, float3(IN.worldPos.zx / 14000.0f + 0.5f, 1.0f)).w));
    float selfShadow = 1.0f;
    [branch] if (selfShadowEnable)
        selfShadow = self_shadow(debugMode.y < 0.5f ? IN.shadowPos.xyz : 0.0f);
    shadow = selfShadow * shadow;

    // ambient occlusion: a little more red light in dark areas, z = for the reflection
    float bright = min(sqrt(occlusion) + 0.25f, 1.0f);
    float3 ao;
    ao.xy = (occlusion + float2((bright - occlusion) * 0.1f, 0.0f)) * 0.75f + 0.25f;
    ao.z = occlusion * 0.5f + 0.5f;
    float benchShadow = 1.0f;
    [branch] if (isOnBench)
        benchShadow = bench_shadow(IN.worldPos.xyz);
    shadow *= benchShadow;
    ao *= lerp(benchplayerShadowAO, 1.0f, benchShadow);
    float down = 1.0f - max(-IN.normal.y, 0.0f);
    float open = min(lerp(down, 1.0f, min(height, 1.0f)), 1.0f);
    ao *= saturate(1.0f - (1.0f - open) * fakeAOScale);
    ao = pow(abs(ao), aoScale);

    float3 unitNormal = normalize(n);
    float3 v = normalize(IN.view);
    float3 l = normalize(-sun_direction.xyz);
    float3 h = normalize(v + l);

    float3 ambient = sh_ambient_skin(n, pow(abs(curvature), sssIndirectScatter));
    float3 reflection = INDIRECT_SPECULAR_TEXTURE.SampleLevel(INDIRECT_SPECULAR_SAMPLER, reflect(-v, n), sqrt(rough) * 4.0f).xyz;

    // sun light on skin: every colour has its own normal, red gets at least as much light as green and green as much as blue
    float scatter = pow(abs(curvature), sssScatter);
    float3 nRed = lerp(n, nSoft, sssNormalFact.x);
    float3 nGreen = lerp(n, nSoft, sssNormalFact.y);
    float3 nBlue = lerp(n, nSoft, sssNormalFact.z);
    float3 skinNdotL;
    skinNdotL.x = dot(nRed, l);
    skinNdotL.y = dot(nGreen, l);
    skinNdotL.z = dot(nBlue, l);
    skinNdotL.xy = max(skinNdotL.xy, skinNdotL.yz);
    skinNdotL.x = max(skinNdotL.x, skinNdotL.z);
    float NdotL = saturate(dot(n, l));
    float3 skin;
    [branch] if (sssUseTexture)
    {
        float4 uv = float4(skinNdotL * 0.5f + 0.5f, min(scatter, 1.0f));
        skin.x = skin_brdf.Sample(Sampler_LinearClamp, uv.xw).x;
        skin.y = skin_brdf.Sample(Sampler_LinearClamp, uv.yw).y;
        skin.z = skin_brdf.Sample(Sampler_LinearClamp, uv.zw).z;
    }
    else
        skin = skin_diffuse(skinNdotL, scatter * sssInvCurvatureMAdd.x + sssInvCurvatureMAdd.y);
    float3 diffuseLight = sun * (skin * sssIntensity + (1.0f - sssIntensity) * NdotL);

    // sun reflection: GGX distribution, Smith shadowing, Schlick fresnel
    float3 f0 = 0.16f * spec * spec;
    float f90 = min(dot(f0, 0.33f) * 50.0f, 1.0f);
    float edge = pow5(1.0f - saturate(dot(v, h)));
    float fresnelV = f0.x + (f90 - f0.x) * edge;
    float LdotH = saturate(dot(l, h));
    float NdotH = saturate(dot(n, h));
    float NdotV = abs(dot(n, v)) + 0.00001f;
    float x = 1.0f - LdotH;
    float x2 = x * x;
    float a = rough * rough;
    float fresnel = f0.x + (f90 - f0.x) * (x2 * x2 * x);
    float a2 = a * a;
    float shadowing = smith(NdotL, a2) * smith(NdotV, a2) / (4.0f * NdotV);
    float3 specularLight = sun * (fresnel * ggx(NdotH, a2) * shadowing);
    diffuseLight *= 1.0f - fresnelV;

    // reflection of the environment, less of it from below
    float facing = saturate(dot(v, unitNormal));
    float below = 1.0f - saturate(-unitNormal.y);
    below = below * below * below;
    edge = pow5(1.0f - facing);
    float fresnelEnv = f0.x + (f90 * below - f0.x) * edge;
    reflection *= min(spec, fresnelEnv) * occlusion * occlusion * 1.5f;

    diffuseLight *= shadow;
    specularLight *= shadow;
    float3 ambientScale = occlusion * ao.xyy;
    float3 ambientLight = ambient * ambientScale;
    float reflectionScale = spec * ao.z;
    float3 reflectionLight = reflection * reflectionScale;

    float3 direct = albedo * diffuseLight + specularLight;
    float3 indirect = albedo * ambientLight + reflectionLight;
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
            if (debug & 16) diffusePart += ambient * ambientScale;
            if (debug & 8) specularPart += specularLight;
            if (debug & 32) specularPart += reflection * reflectionScale;
            if (debug & 2) diffusePart *= albedo;
            result = diffusePart + specularPart;
        }
    }
    return lerp(result, normalize(IN.normal) * 0.5f + 0.5f, debugMode.x);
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

technique basic_face_recalc
{
    pass P0
    {
        AlphaBlendEnable = false;
        SrcBlend = SrcAlpha;
        DestBlend = InvSrcAlpha;
        ZEnable = true;
        ZWriteEnable = true;
        CullMode = CW;
        VertexShader = compile vs_5_0 vs_recalc();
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
