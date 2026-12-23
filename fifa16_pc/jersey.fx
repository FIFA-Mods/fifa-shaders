// jersey.fx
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
float jersey_nameLayout : global = 0.0f;
float4 jersey_decalBounds : global = { 1.0f, 1.0f, 1.0f, 1.0f };
float4 jersey_frontNumTensBound : global = { 1.0f, 1.0f, 1.0f, 1.0f };
float4 jersey_backNumTensBound : global = { 1.0f, 1.0f, 1.0f, 1.0f };
float4 jersey_frontNumUnitsBound : global = { 1.0f, 1.0f, 1.0f, 1.0f };
float4 jersey_backNumUnitsBound : global = { 1.0f, 1.0f, 1.0f, 1.0f };
float4 jersey_nameBound : global = { 1.0f, 1.0f, 1.0f, 1.0f };
float4 jersey_nameArcCenter : global = { 1.0f, 1.0f, 1.0f, 1.0f };
float4 jersey_nameColor : global = { 1.0f, 1.0f, 1.0f, 1.0f };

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
Texture2D jerseyName;
Texture2DArray wrinkleMap;
Texture2D twistMaskTexture;

SamplerState twistMaskSampler = sampler_state
{
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = Linear;
    AddressU = Wrap;
    AddressV = Wrap;
};

float4 PixelOutputConstants = { 1.0f, 1.0f, 1.0f, 1.0f };

Texture2DArray jerseyPullMap;

SamplerState HEIGHTMAP_SAMPLER = sampler_state
{
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = Linear;
    AddressU = Wrap;
    AddressV = Wrap;
};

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
    float4 shadowPos : TEXCOORD6;   // world position, the pixel shader moves it into the shadow map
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
    OUT.shadowPos = pos;
    OUT.position = mul(pos, WorldViewProjection);
    return OUT;
}

// Pulls the cloth in the direction jerseyPullDisplacement, jerseyPullMap contains the strength.
float pull_height(float2 uv)
{
    return jerseyPullMap.SampleLevel(HEIGHTMAP_SAMPLER, float3(uv, jerseyPullIndex), 0.0f).x;
}

// neighbours outside of the pulled area do not count
float pull_neighbour(float height, float center)
{
    return height / (center + 0.00001f) < 0.75f ? center : height;
}

void pull_cloth(inout float3 position, inout float3 normal, float3 tangent, float2 uv)
{
    float3 binormal = cross(tangent, normal);
    float down = pull_height(uv + float2(0.0f, 1.0f / 512.0f));
    float center = pull_height(uv);
    down = pull_neighbour(down, center);
    float3 toDown = binormal * 0.25f + down * jerseyPullDisplacement.xyz - center * jerseyPullDisplacement.xyz;
    float right = pull_height(uv + float2(1.0f / 512.0f, 0.0f));
    right = pull_neighbour(right, center);
    float3 toRight = tangent * 0.25f + right * jerseyPullDisplacement.xyz - center * jerseyPullDisplacement.xyz;
    normal = normalize(cross(toDown, toRight));
    position += center * jerseyPullDisplacement.xyz;
}

VS_OUTPUT vs_pull(VS_INPUT IN)
{
    VS_OUTPUT OUT;
    float4x3 m = skin_matrix(IN.blendIndices, IN.blendWeight, IN.blendIndices2, IN.blendWeight2);
    float3 position = mul(float4(IN.position, 1.0f), m);
    float3 normal = mul(IN.normal.xyz, (float3x3)m);
    float3 tangent = mul(IN.tangent.xyz, (float3x3)m);
    pull_cloth(position, normal, tangent, IN.uv);

    OUT.normal = normal;
    OUT.view = normalize(EyePt.xyz - position);
    float4 pos = float4(position, 1.0f);
    OUT.worldPos = pos;
    OUT.uv = IN.uv;
    OUT.tangent = tangent;
    OUT.binormal = cross(normal, tangent);
    OUT.shadowPos = pos;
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
    OUT.shadowPos = pos;
    OUT.position = mul(pos, WorldViewProjection);
    return OUT;
}

VS_OUTPUT vs_cloth_pull(VS_INPUT_CLOTH IN)
{
    VS_OUTPUT OUT;
    float3 position = IN.position;
    float3 normal = IN.normal.xyz;
    float3 tangent = IN.tangent.xyz;
    pull_cloth(position, normal, tangent, IN.uv);

    OUT.normal = normal;
    OUT.view = normalize(EyePt.xyz - position);
    float4 pos = float4(position, 1.0f);
    OUT.worldPos = pos;
    OUT.uv = IN.uv;
    OUT.tangent = tangent;
    OUT.binormal = cross(normal, tangent);
    OUT.shadowPos = pos;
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

// how clean this pixel is, 1 = no dirt. The mask divides the surface into four areas, "intensity" has the dirt of each
float dirt_texture(float2 uv, float4 intensity)
{
    float mask = dirtMaskTexture.Sample(Sampler_PointWrap, uv).x;
    float4 area;
    area.x = step(0.75f, mask) - step(1.0f, mask);
    area.y = step(0.5f, mask) - step(0.74f, mask);
    area.z = step(0.25f, mask) - step(0.49f, mask);
    area.w = step(0.01f, mask) - step(0.24f, mask);
    float layer = dot(intensity, area) * 2.0f;
    float next = trunc(layer + 1.0f);
    float a = dirtMapArray.Sample(Sampler_LinearClamp, float3(uv, trunc(layer))).x;
    float b = dirtMapArray.Sample(Sampler_LinearClamp, float3(uv, next)).x;
    return lerp(a * a, b * b, frac(layer));
}

float3 dirt_color(float3 albedo, float clean)
{
    float3 dirt = player_dirtColorDirt.xyz * player_dirtColorDirt.xyz;
    float3 grass = player_dirtColorGrass.xyz * player_dirtColorGrass.xyz;
    float3 color = lerp(grass, dirt, 1.0f - saturate(clean * player_dirtColorOffset));
    return max(albedo * color, float3(0.038f, 0.023f, 0.012f));
}

float pow5(float x) { return x * square(x * x); }

// diffuse light of Disney (Burley), minus the factor 1 / pi
float burley(float NdotV, float NdotL, float VdotL, float rough)
{
    float LdotH = sqrt((VdotL + 1.0f) * 0.5f);
    NdotV = saturate(NdotV);
    NdotL = saturate(NdotL);
    float f90 = 2.0f * LdotH * LdotH * rough - 0.5f;
    float inLight = 1.0f + f90 * pow5(1.0f - NdotL);
    float inView = 1.0f + f90 * pow5(1.0f - NdotV);
    return inLight * inView;
}

float2 sample_wrinkle(float2 uv, float layer)
{
    return wrinkleMap.Sample(Sampler_LinearClamp, float3(uv, layer)).xy * 2.0f - 1.0f;
}

// wrinkles of a twisted body: the mask selects the weights, layers 0 to 6 go from one side to the other
float3 wrinkle_normal(float2 uv)
{
    float3 mask = twistMaskTexture.Sample(twistMaskSampler, uv).xyz;
    float twist = dot(jersey_wrinkle_blend_weights.xyz, mask);
    float left = saturate(twist);
    float right = saturate(-twist);
    float layer = (left + 1.0f - right) * 3.0f;
    float first = floor(layer);
    float last = ceil(layer);
    float amount = layer - first;
    float2 n = lerp(sample_wrinkle(uv, first), sample_wrinkle(uv, last), amount);
    float sub = saturate(dot(jersey_wrinkle_blend_weight_sub.xyz, mask));
    n = lerp(n, sample_wrinkle(uv, 7.0f), smoothstep(0.0f, 1.0f, sub));
    return normalize(float3(n, 1.0f));
}

float4 to_linear(float4 color) { return float4(color.xyz * color.xyz, color.w); }

// bounds: xy = upper left, zw = lower right corner of the area
float2 bounds_uv(float2 uv, float4 bounds)
{
    return (uv - bounds.xy) / (bounds.zw - bounds.xy);
}

// for areas on the back: the texture is turned by 180 degrees
float2 bounds_uv_back(float2 uv, float4 bounds)
{
    return 1.0f - (uv - bounds.zw) / (bounds.xy - bounds.zw);
}

// bends the straight name texture around jersey_nameArcCenter
float2 name_arc_uv(float2 uv)
{
    float radius = abs(jersey_nameBound.y - jersey_nameArcCenter.y);
    float2 d = uv - jersey_nameArcCenter.xy;
    float2 n = normalize(d);
    float2 arc;
    arc.x = atan(n.x / abs(n.y)) * radius;
    arc.y = d.y / abs(n.y);
    return arc + jersey_nameArcCenter.xy;
}

// crest, numbers and name; w = coverage
float4 kit_print(float2 uvCrest, float2 uvNumbers, float2 uvName)
{
    float4 print = to_linear(tex_decalmap.Sample(Sampler_LinearBorder, bounds_uv(uvCrest, jersey_decalBounds)));
    print += to_linear(numberTens.Sample(Sampler_LinearBorder, bounds_uv(uvNumbers, jersey_frontNumTensBound)));
    print += to_linear(numberUnits.Sample(Sampler_LinearBorder, bounds_uv(uvNumbers, jersey_frontNumUnitsBound)));
    print += to_linear(numberTens.Sample(Sampler_LinearBorder, bounds_uv_back(uvNumbers, jersey_backNumTensBound)));
    print += to_linear(numberUnits.Sample(Sampler_LinearBorder, bounds_uv_back(uvNumbers, jersey_backNumUnitsBound)));

    float2 nameUV = jersey_nameLayout != 0.0f ? name_arc_uv(uvName) : uvName;
    float name = jerseyName.Sample(Sampler_LinearBorder, bounds_uv_back(nameUV, jersey_nameBound)).x;
    float4 nameColor = saturate(min(name * 0.28f + 0.72f, name * 3.6f - 0.54f)) * jersey_nameColor;
    return print + nameColor * nameColor;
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

// position in the shadow map, offsetsize: place of this player in it
float3 shadow_space(float3 worldPos)
{
    float4 p = mul(float4(worldPos, 1.0f), LightViewProj1);
    return float3((p.xy * float2(0.5f, -0.5f) + 0.5f) * offsetsize.zw + offsetsize.xy, p.z);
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

float3 unpack_normal(float2 n, float strength)
{
    return normalize(float3((n * 2.0f - 1.0f) * strength, 1.0f));
}

// turns the detail normal d into the direction of the normal n
float3 combine_normals(float3 n, float3 d)
{
    return normalize(n.x * float3(d.z, d.y, -d.x) + n.y * float3(d.x, d.z, -d.y) + n.z * d);
}

float3 shade(VS_OUTPUT IN)
{
    // material: x = specular, y = weave pattern, z = roughness
    float3 coeff = coeffMap.SampleBias(Sampler_AnisoWrap, IN.uv, 0.0f).xyz;

    // weave of the fabric: xy = normal, z = occlusion
    float3 weave = weavePatternNormalMap.Sample(Sampler_LinearWrap, float3(IN.uv * float2(100.0f, 80.0f), coeff.y * 3.0f)).xyz;
    float3 weaveNormal = unpack_normal(weave.xy, weaveBumpiness);
    float3 bump = wrinkle_normal(IN.uv);

    float2 uvDiffuse = IN.uv + -bump.xy * perturb_diffuse * perturb_scale;
    float2 uvCrest = IN.uv + -bump.xy * perturb_crest * perturb_scale;
    float3 color = diffuseTexture.Sample(Sampler_LinearWrap, uvDiffuse).xyz;
    float3 albedo = color * color;
    float2 uvNumbers = IN.uv + -bump.xy * perturb_numbers * perturb_scale;
    float2 uvName = IN.uv + -bump.xy * perturb_name * perturb_scale;
    float4 decal = kit_print(uvCrest, uvNumbers, uvName);
    albedo = lerp(albedo, decal.xyz, decal.w);

    float clean = dirt_texture(uvDiffuse, DirtIntensityBody);
    float3 dirtColor = dirt_color(albedo, clean);
    float dirty = 1.0f - clean;
    albedo = lerp(albedo, dirtColor, dirty) * albedoScale;

    // dirt and print cover the weave
    float cover = saturate(dirty * 0.75f + decal.w);
    float3 detail = lerp(weaveNormal, bump, cover);
    float weaveOcclusion = lerp(weave.z, 1.0f, cover);
    float3 n = combine_normals(bump, detail);
    n = normalize(mul(n, float3x3(IN.tangent, IN.binormal, IN.normal)));
    float rough = roughness * coeff.z + dirty * 0.375f;
    float spec = specular * coeff.x - dirty * 0.15f;
    // the print is smoother than the fabric
    rough = saturate(rough - decal.w * 0.2f);
    spec = saturate(spec + decal.w * 0.1f);
    rough = max(rough, 0.01f);

    float3 sun = sun_color.xyz * sun_color.w;
    float height = IN.worldPos.y * 0.005f;

    // shadows: the stadium map covers 14000 x 14000 units around the centre
    float shadow = square(square(coverageMap.Sample(Sampler_LinearClamp, float3(IN.worldPos.zx / 14000.0f + 0.5f, 1.0f)).w));
    float selfShadow = 1.0f;
    [branch] if (selfShadowEnable)
        selfShadow = self_shadow(shadow_space(IN.shadowPos.xyz + n), 1.0f);
    shadow = selfShadow * shadow;
    float occlusion = lerp(occlusionMap_dry.Sample(Sampler_LinearWrap, IN.uv).x, occlusionMap_wet.Sample(Sampler_LinearWrap, IN.uv).x, saturate(WetAmount));
    float benchShadow = 1.0f;
    [branch] if (isOnBench)
        benchShadow = bench_shadow(IN.worldPos.xyz);
    shadow *= benchShadow;

    // ambient occlusion: texture, bench, darker near the ground where the surface points down
    float ao = occlusion * lerp(benchplayerShadowAO, 1.0f, benchShadow);
    float down = 1.0f - max(-IN.normal.y, 0.0f);
    float open = min(lerp(down, 1.0f, min(height, 1.0f)), 1.0f);
    float fakeOcclusion = saturate(1.0f - (1.0f - open) * fakeAOScale);
    shadow *= weaveOcclusion;
    ao *= fakeOcclusion;
    ao *= weaveOcclusion;
    ao = pow(abs(ao), aoScale);

    float3 v = normalize(IN.view);
    float3 l = normalize(-sun_direction.xyz);
    float3 r = normalize(reflect(-v, n));
    float3 h = normalize(l + v);

    float3 ambient = sh_ambient(n);
    float lod = sqrt(rough) * 4.0f;
    float3 reflection = INDIRECT_SPECULAR_TEXTURE.SampleLevel(INDIRECT_SPECULAR_SAMPLER, fix_cube_lookup(r, 512.0f, lod), lod).xyz;

    // sun: GGX distribution, Smith shadowing, Schlick fresnel
    float rawNdotV = dot(n, v);
    float NdotV = abs(rawNdotV) + 0.00001f;
    float NdotL = max(dot(l, n), 0.0f);
    float LdotH = max(dot(l, h), 0.0f);
    float NdotH = max(dot(n, h), 0.0f);
    float a2 = square(rough * rough);
    float distribution = ggx(NdotH, a2);
    float shadowing = smith(NdotL, a2) * smith(NdotV, a2) / (4.0f * NdotV);
    float3 f0 = lerp(0.16f * spec * spec, albedo, metallic);
    float f90 = saturate(dot(f0, 0.33f) * 50.0f);
    float f = 1.0f - LdotH;
    f = square(f * f) * f;
    float3 fresnel = f0 + (f90 - f0) * f;

    float3 diffuseLight = sun * burley(rawNdotV, NdotL, dot(v, l), rough) * NdotL;
    float3 specularLight = sun * distribution * shadowing;
    float diffuseAmount = max(1.0f - metallic, 0.0f);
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

// the inside of the cloth is darker
float4 ps_main(VS_OUTPUT IN, bool isFrontFace : SV_IsFrontFace) : SV_TARGET
{
    float3 color = shade(IN);
    if (isFrontFace)
        color *= backFaceFade;
    return float4(color, 0.0f);
}

float4 ps_pull(VS_OUTPUT IN) : SV_TARGET
{
    return float4(shade(IN), 0.0f);
}

float4 ps_fade(VS_OUTPUT IN) : SV_TARGET
{
    float3 color = shade(IN);
    return float4(lerp(color, FadeColor.xyz, FadeColor.w), Transparency);
}

// lighting of FIFA 14 with a Beckmann highlight
float4 ps_pull_fifa14(VS_OUTPUT IN, bool isFrontFace : SV_IsFrontFace) : SV_TARGET
{
    float3 color = diffuseTexture.Sample(Sampler_LinearWrap, IN.uv).xyz;
    float3 albedo = color * color;
    float4 decal = kit_print(IN.uv, IN.uv, IN.uv);
    albedo = lerp(albedo, decal.xyz, decal.w);
    float clean = dirt_texture(IN.uv, DirtIntensityBody);
    float3 dirtColor = dirt_color(albedo, clean);
    albedo = lerp(albedo, dirtColor, 1.0f - clean);

    float3 bump = wrinkle_normal(IN.uv);
    float3 n = normalize(mul(bump, float3x3(IN.tangent, IN.binormal, IN.normal)));

    // light on the ground at the point where the line in the direction coveragemap_param_0 hits it
    float2 ground = -IN.worldPos.y / coveragemap_param_0.y * coveragemap_param_0.zx + IN.worldPos.zx;
    float3 coverage = coverageMap.Sample(Sampler_LinearClamp, float3(ground / 14000.0f + 0.5f, 1.0f)).xyz;
    coverage = coverage * coverage * 2.0f;

    float3 l = normalize(-keyLgt_param_0.xyz);
    float3 v = normalize(IN.view);

    // material: x = specular, y = weave pattern, z = exponent of the ambient occlusion
    float3 coeff = coeffMap.SampleBias(Sampler_AnisoWrap, IN.uv, diffuseSpecTextureBias.y).xyz;
    float weave = weavePatternAOMap.Sample(Sampler_LinearWrap, float3(IN.uv * float2(80.0f, 60.0f), coeff.y * 3.0f)).x;
    float specMask = coeff.x * weave * mtl_param_2.y;
    float aoExponent = coeff.z * mtl_param_2.z;
    float occlusion = lerp(occlusionMap_dry.Sample(Sampler_LinearWrap, IN.uv).x, occlusionMap_wet.Sample(Sampler_LinearWrap, IN.uv).x, saturate(WetAmount));
    float ao = pow(abs(occlusion), aoExponent);
    float2 envScale = ao * envLgt_param_0.wx;

    float shadow = 1.0f;
    [branch] if (selfShadowEnable)
        shadow = self_shadow(IN.shadowPos.xyz, shadow_param_0.w);   // the original really uses the world position here

    float NdotL = saturate(dot(n, l));
    float3 h = normalize(l + v);
    float keyDiffuse = shadow * NdotL;
    float2 minLight = lerp(ambientMinDifSpec, 1.0f, ao);
    keyDiffuse *= minLight.x;

    // fresnel for the view and for the half vector
    float NdotV = abs(dot(n, v));
    float2 edge = float2(1.0f - NdotV, NdotV);
    edge *= edge;
    edge *= edge;
    float grazing = edge.x;
    float facing = edge.y;
    float fresnel = lerp(grazing, square(square(1.0f - abs(dot(h, v)))), fresnelBias);
    float m = min(1.01f - saturate(mtl_param_2.x * 0.01f), 1.0f);
    fresnel += fresnelCore_KeyEnv.x * (1.0f - fresnel);

    // Beckmann distribution
    float NdotH = dot(h, n);
    float LdotV = dot(l, v);
    float geometry = NdotL * 0.5f / (LdotV + 1.0f);
    float m2 = m * m;
    float NdotH4 = square(NdotH * NdotH);
    float tangent = sqrt(1.0f - NdotH * NdotH) / NdotH;
    float distribution = exp(-(tangent * tangent) / m2) / (m2 * NdotH4);
    float keySpecular = NdotL * max(distribution * fresnel * geometry, 0.0f);
    keySpecular *= shadow;
    keySpecular *= minLight.y;

    // reflection
    float3 r = reflect(-v, n);
    r = lerp(r, n, grazing * specReflBias);
    float lod = m * specCubeMAdd.x + specCubeMAdd.y + grazing * specCubeFresnelMAdd.x + specCubeFresnelMAdd.y;
    float4 envSpec = envSpecTexture.SampleLevel(Sampler_LinearClamp, r, lod);
    float3 specular = envSpec.xyz / envSpec.w;
    float strength = grazing + facing * fresnelCore_KeyEnv.y;
    specular *= saturate(envLgt_param_0.y + (1.0f - envLgt_param_0.y) * strength);
    specular *= envScale.y;

    // environment light
    float4 envTexture = envDiffuseTexture.Sample(Sampler_LinearClamp, n);
    float3 env = envTexture.xyz / envTexture.w;
    env = env * env + envLgt_param_1.y;
    env = lerp(env, dot(env, float3(0.299f, 0.587f, 0.114f)), envLgt_param_1.x);
    env *= 1.0f - saturate(-n.y) * saturate((IN.worldPos.y - envLgt_param_1.w) / envLgt_param_1.w);
    env *= envScale.x;

    float3 diffuse = (coverage * keyDiffuse + env) * albedo;
    float weaveLight = saturate(weave + 0.42f);
    float3 keyColor = keyLgt_param_2.xyz * keyLgt_param_2.w * keySpecular;
    specular = keyColor * coverage + specular;
    float3 result = diffuse * weaveLight + specular * (albedo * specMask);
    if (isFrontFace)
        result *= ambientMinDifSpec.x;
    return float4(result, 0.0f);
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
        CullMode = None;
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
        CullMode = None;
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
        CullMode = None;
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
        CullMode = None;
        VertexShader = compile vs_5_0 vs_main();
        PixelShader = compile ps_5_0 ps_fade();
    }
}

technique clothpull
{
    pass P0
    {
        AlphaBlendEnable = false;
        ColorWriteEnable = 7;
        ZEnable = true;
        ZWriteEnable = true;
        CullMode = None;
        VertexShader = compile vs_5_0 vs_pull();
        PixelShader = compile ps_5_0 ps_pull_fifa14();
    }
}

technique clothpull_pbr
{
    pass P0
    {
        AlphaBlendEnable = false;
        ColorWriteEnable = 7;
        ZEnable = true;
        ZWriteEnable = true;
        CullMode = None;
        VertexShader = compile vs_5_0 vs_pull();
        PixelShader = compile ps_5_0 ps_pull();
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
        CullMode = None;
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
        CullMode = None;
        VertexShader = compile vs_5_0 vs_cloth();
        PixelShader = compile ps_5_0 ps_main();
    }
}

technique simplecloth_pull_pbr
{
    pass P0
    {
        AlphaBlendEnable = false;
        ColorWriteEnable = 7;
        ZEnable = true;
        ZWriteEnable = true;
        CullMode = None;
        VertexShader = compile vs_5_0 vs_cloth_pull();
        PixelShader = compile ps_5_0 ps_main();
    }
}
