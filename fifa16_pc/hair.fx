// hair.fx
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
float4 hair_param_0 : global = { 1.0f, 0.0f, 0.0f, 0.0f };
float4 hair_param_1 : global = { 1.0f, 1.0f, 1.0f, 1.0f };
float4 hair_param_2 : global = { 1.0f, 1.0f, 1.0f, 1.0f };
float4 hairColor : global = { 0.5f, 0.5f, 0.5f, 1.0f };
float4 PixelOutputConstants = { 1.0f, 1.0f, 1.0f, 1.0f };
float4 screen_info : pfx_common;
float4 camera_info : pfx_common;
int msaa_numSamples : pfx_common;

Texture2D depthmap_texture;

SamplerState depthmap_sampler = sampler_state
{
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = None;
    AddressU = Clamp;
    AddressV = Clamp;
};

Texture2D depthmap_point_texture;

SamplerState depthmap_pointsampler = sampler_state
{
    MinFilter = Point;
    MagFilter = Point;
    MipFilter = None;
    AddressU = Clamp;
    AddressV = Clamp;
};

Texture2D frame_buffer_texture;

SamplerState frame_buffer_sampler = sampler_state
{
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = None;
    AddressU = Clamp;
    AddressV = Clamp;
};

Texture2D frame_buffer_pointtexture;

SamplerState frame_buffer_pointsampler = sampler_state
{
    MinFilter = Point;
    MagFilter = Point;
    MipFilter = None;
    AddressU = Clamp;
    AddressV = Clamp;
};

Texture2D dof_blur0_texture;

SamplerState dof_blur0_sampler = sampler_state
{
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = None;
    AddressU = Clamp;
    AddressV = Clamp;
};

Texture2D dof_blur1_texture;

SamplerState dof_blur1_sampler = sampler_state
{
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = None;
    AddressU = Clamp;
    AddressV = Clamp;
};

Texture2D dof_blur2_texture;

SamplerState dof_blur2_sampler = sampler_state
{
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = None;
    AddressU = Clamp;
    AddressV = Clamp;
};

Texture2D dof_blur3_texture;

SamplerState dof_blur3_sampler = sampler_state
{
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = None;
    AddressU = Clamp;
    AddressV = Clamp;
};

float4 dof_coeff_phy : global = { 0.0f, 0.0f, 0.0f, 1.0f };
float4 dof_coeff : global = { 0.0f, 1.0f, 0.0f, 0.0f };
float dof_cutoff : global = 0.0f;
float2 dof_coc : global = { 0.3f, 0.3f };
float4 dof_kernel : global = { 0.8f, 0.4f, 0.2f, 0.1f };
float dof_edgepower : global = 0.5f;
int dof_debugswitch : global = 0;
float4 depthcolorcube_params : pfx_depthcolorcube = { -1.0f, -1.0f, -1.0f, -1.0f };
float depthcolorcube_weight : pfx_depthcolorcube = 1.0f;
float depthcolorcube_exposure : pfx_depthcolorcube = 1.0f;
float4x4 ProjectionInverse : xform;
float4 depthcolorcube_invview1 : pfx_depthcolorcube;
float4 depthcolorcube_heightparms : pfx_depthcolorcube;

Texture3D depth_colourcube_texture;

SamplerState depth_colourcube_sampler = sampler_state
{
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = None;
    AddressU = Clamp;
    AddressV = Clamp;
};

cbuffer DepthColourCubeParams
{
    float4 tintColour;
    uint tintEnabled;
};

Texture2D diffuseTexture;
Texture2D coeffMap;
TextureCube envDiffuseTexture;
TextureCube cubicEnvMap;

float lgtMap_useDynamicEncoding : global = 1.0f;

Texture2DArray coverageMap;
Texture2D SkinningTexture;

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

Texture2D particles_texture;

SamplerState particles_sampler = sampler_state
{
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = None;
    AddressU = Clamp;
    AddressV = Clamp;
};

Texture2D particles_depth_texture;

SamplerState particles_depth_sampler = sampler_state
{
    MinFilter = Point;
    MagFilter = Point;
    MipFilter = None;
    AddressU = Clamp;
    AddressV = Clamp;
};

float4 UpsampleOffsets;
float4 CameraInfo;
float specularPrimary = 0.0f;
float specularSecondary = 0.0f;
float auto_exposure = 0.0f;

struct VS_INPUT
{
    float4 position : POSITION0;    // w = ambient occlusion
    float4 normal : NORMAL0;
    float4 tangent : TANGENT0;
    float2 uv : TEXCOORD0;
    float2 uvAlpha : TEXCOORD1;
    uint4 blendIndices : BLENDINDICES0;
    float4 blendWeight : BLENDWEIGHT0;
};

struct VS_OUTPUT
{
    float3 normal : TEXCOORD0;
    float3 view : TEXCOORD1;
    float4 worldPos : TEXCOORD2;
    float4 uv : TEXCOORD3;          // xy = colour, zw = alpha
    float2 depth : TEXCOORD6;
    float occlusion : COLOR0;
    float3 tangent : TEXCOORD4;
    float2 screenUv : TEXCOORD7;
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

float2 screen_uv(float4 position)
{
    float2 uv = position.xy / position.w * 0.5f + 0.5f;
    uv.y = 1.0f - uv.y;
    return uv;
}

VS_OUTPUT vs_main(VS_INPUT IN)
{
    VS_OUTPUT OUT;
    float4x3 m = skin_matrix(IN.blendIndices, IN.blendWeight);
    float3 position = mul(float4(IN.position.xyz, 1.0f), m);
    OUT.normal = mul(IN.normal.xyz, (float3x3)m);
    OUT.view = normalize(EyePt.xyz - position);
    float4 pos = float4(position, 1.0f);
    OUT.worldPos = pos;
    OUT.uv.xy = IN.uv;
    OUT.uv.zw = IN.uvAlpha;
    OUT.position = mul(pos, WorldViewProjection);
    OUT.depth = OUT.position.zw;
    OUT.occlusion = IN.position.w;
    OUT.tangent = mul(IN.tangent.xyz, (float3x3)m);
    OUT.screenUv = screen_uv(OUT.position);
    return OUT;
}

struct VS_INPUT_SILHOUETTE
{
    float4 position : POSITION0;
    float4 uvAlpha : TEXCOORD1;
    uint4 blendIndices : BLENDINDICES0;
    float4 blendWeight : BLENDWEIGHT0;
};

struct VS_OUTPUT_SILHOUETTE
{
    float2 uv : TEXCOORD0;
    float4 position : SV_POSITION;
};

VS_OUTPUT_SILHOUETTE vs_silhouette(VS_INPUT_SILHOUETTE IN)
{
    VS_OUTPUT_SILHOUETTE OUT;
    OUT.uv = IN.uvAlpha.xy;
    float3 position = mul(float4(IN.position.xyz, 1.0f), skin_matrix(IN.blendIndices, IN.blendWeight));
    OUT.position = mul(float4(position, 1.0f), WorldViewProjection);
    return OUT;
}

// simulated hair, the vertices are in world space already
struct VS_INPUT_CLOTH
{
    float3 position : POSITION0;
    float4 normal : NORMAL0;
    float4 tangent : TANGENT0;
    float2 uv : TEXCOORD0;
    float2 uvAlpha : TEXCOORD1;
};

VS_OUTPUT vs_cloth(VS_INPUT_CLOTH IN)
{
    VS_OUTPUT OUT;
    OUT.normal = IN.normal.xyz;
    OUT.view = normalize(EyePt.xyz - IN.position);
    float4 pos = float4(IN.position, 1.0f);
    OUT.worldPos = pos;
    OUT.uv.xy = IN.uv;
    OUT.uv.zw = IN.uvAlpha;
    OUT.occlusion = 1.0f;
    OUT.position = mul(pos, WorldViewProjection);
    OUT.depth = OUT.position.zw;
    OUT.tangent = IN.tangent.xyz;
    OUT.screenUv = screen_uv(OUT.position);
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

// 1 = lit, shadow of the stadium on the bench
float bench_shadow(float3 worldPos)
{
    float4 p = mul(float4(worldPos, 1.0f), shadowMapLightViewProj);
    p.xyz /= p.w;
    float2 uv = p.xy * float2(0.5f, -0.5f) + 0.5f;
    float depth = stadiumShadowMap.Sample(Sampler_PointWrap, uv).x;
    return depth > max(p.z, 0.0f) ? 1.0f : 0.0f;
}

// limit between the solid part of the hair and the transparent part, they are drawn in different passes
#define ALPHA_SOLID (196.0f / 255.0f)

// coeffMap: x or z = alpha, y = amount of the original texture colour
float select_alpha(float2 xz)
{
    return hair_param_0.x > 0.0f ? xz.y : xz.x;
}

float hair_alpha(float2 uv)
{
    return select_alpha(coeffMap.Sample(Sampler_LinearWrap, uv).xz);
}

// hairColor as overlay on the texture
float3 hair_albedo(float3 color, float amount)
{
    color *= color;
    float3 overlay = color.y < 0.5f ? 2.0f * (color * hairColor.xyz) : 1.0f - 2.0f * (1.0f - color) * (1.0f - hairColor.xyz);
    return lerp(overlay, color, amount);
}

// highlight along the strands (Kajiya-Kay), t = direction of the strand
float strand_specular(float3 t, float3 h, float exponent)
{
    float TdotH = dot(t, h);
    float sinTH = sqrt(1.0f - TdotH * TdotH);
    return smoothstep(-1.0f, 0.0f, TdotH) * pow(sinTH, exponent);
}

// result: w = alpha
float4 shade(VS_OUTPUT IN)
{
    float2 alphaXZ = coeffMap.Sample(Sampler_LinearWrap, IN.uv.zw).xz;
    float amount = coeffMap.Sample(Sampler_LinearWrap, IN.uv.xy).y;
    float alpha = select_alpha(alphaXZ);
    float4 base = diffuseTexture.Sample(Sampler_LinearWrap, IN.uv.xy);
    float3 albedo = hair_albedo(base.xyz, amount);
    float3 n = normalize(IN.normal);
    float3 sun = sun_color.xyz * sun_color.w;

    // shadows: the stadium map covers 14000 x 14000 units around the centre
    float shadow = square(square(coverageMap.Sample(Sampler_LinearClamp, float3(IN.worldPos.zx / 14000.0f + 0.5f, 1.0f)).w));
    shadow = saturate(dot(n, -sun_direction.xyz)) * shadow;
    float benchShadow = 1.0f;
    [branch] if (isOnBench)
        benchShadow = bench_shadow(IN.worldPos.xyz);
    shadow *= benchShadow;
    shadow = min(shadow, 1.0f);

    float3 v = normalize(IN.view);
    float3 l = normalize(-sun_direction.xyz);
    float3 t2 = normalize(IN.tangent - base.w * 0.5f);
    float3 t1 = normalize(IN.tangent + 0.15f);
    float TdotL = dot(IN.tangent, l);
    float3 diffuseLight = sqrt(max(1.0f - TdotL * TdotL, 0.1f)) * sun;
    float3 ambient = sh_ambient(n);
    // two highlights: the first in the colour of the sun, the second in the colour of the hair
    float exponent = (1.0f - roughness) * 1000.0f;
    float3 h = normalize(v + l);
    float3 specularLight = strand_specular(t1, h, exponent) * specularPrimary + albedo * (strand_specular(t2, h, exponent) * specularSecondary);
    specularLight *= sun;
    shadow *= IN.occlusion;
    diffuseLight *= shadow;
    specularLight *= shadow;
    float ao = lerp(benchplayerShadowAO, 1.0f, benchShadow) * IN.occlusion;
    float3 ambientLight = ambient * ao;
    specularLight *= base.w;
    float3 result = (albedo * diffuseLight + specularLight) + albedo * ambientLight;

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
            if (debug & 2) diffusePart *= albedo;
            result = diffusePart + specularPart;
        }
    }
    return float4(result, alpha);
}

float4 ps_main(VS_OUTPUT IN) : SV_TARGET
{
    float4 color = shade(IN);
    if (color.w <= ALPHA_SOLID) discard;
    color.w = hair_param_0.x == 0.0f ? color.w : 1.0f;
    return color;
}

float view_depth(float depth)
{
    return CameraInfo.z - CameraInfo.x / (-depth - CameraInfo.y);
}

// 0 = near plane, 1 = far plane
float linear_depth(float depth)
{
    float near = view_depth(0.0f);
    float far = view_depth(1.0f);
    float z = view_depth(depth);
    return (z - near) / (far - near);
}

// particle layer over the hair: four texels, weighted by how close their depth is
float4 particle_color(float2 uv, float depth)
{
    float2 texel[4] = { uv + UpsampleOffsets.xz, uv + UpsampleOffsets.xw, uv + UpsampleOffsets.yz, uv + UpsampleOffsets.yw };
    float4 sum = 0.0f;
    float total = 0.0f;
    [unroll] for (int i = 0; i < 4; i++)
    {
        float weight = 1.0f / (abs(depth - particles_depth_texture.Sample(particles_sampler, texel[i]).x) + 0.00001f);
        total += weight;
        sum += particles_texture.Sample(particles_sampler, texel[i]) * weight;
    }
    return sqrt(sum / total);
}

// 0 = sharp, 1 = completely out of focus
float blur_amount(float depth)
{
    float coc = clamp(abs(dof_coeff_phy.x - dof_coeff_phy.y * depth) + dof_coeff_phy.z, 0.0f, dof_coeff_phy.w);
    return min(pow(max(coc - 0.08f, 0.0f) / 0.3f, 0.2f), 1.0f);
}

// tint by distance and height, compare ps_main in depthcolourcube.fx of FIFA 14
float3 depth_tint(float3 color, float3 worldPos, float dist)
{
    float height = dot(depthcolorcube_invview1, float4(worldPos, 1.0f)) - depthcolorcube_heightparms.x;
    height = min(max(height, 0.0f) * depthcolorcube_heightparms.z, 1.0f);
    // full effect nearer than x and farther than w, none between y and z
    float amount = 0.0f;
    if (dist < depthcolorcube_params.y)
        amount = saturate((depthcolorcube_params.y - dist) / (depthcolorcube_params.y - depthcolorcube_params.x));
    else if (dist > depthcolorcube_params.z)
        amount = saturate((dist - depthcolorcube_params.z) / (depthcolorcube_params.w - depthcolorcube_params.z));
    float3 tint = color;
    if (tintEnabled)
        tint = lerp(color, tintColour.xyz * depthcolorcube_exposure, tintColour.w);
    amount = (1.0f - height) * amount * depthcolorcube_weight;
    return lerp(color, tint, amount);
}

// transparent part, drawn after the post effects: focus, exposure, tint and particles are applied here
float4 ps_after_pfx(VS_OUTPUT IN) : SV_TARGET
{
    float4 color = shade(IN);
    if (color.w > ALPHA_SOLID) discard;
    color.w *= 1.0f - blur_amount(IN.depth.x / IN.depth.y);
    color.xyz *= auto_exposure;
    color.xyz = depth_tint(color.xyz, IN.worldPos.xyz, IN.depth.x);
    float4 particles = particle_color(IN.screenUv, linear_depth(IN.position.z));
    return float4(lerp(color.xyz, particles.xyz, particles.w), color.w);
}

float4 ps_after_pfx_depth(VS_OUTPUT IN) : SV_TARGET
{
    float alpha = hair_alpha(IN.uv.zw);
    if (alpha > 196.0f / 255.0f) discard;
    if (alpha <= 32.0f / 255.0f) discard;
    return float4(linear_depth(IN.position.z), 0.0f, 0.0f, 0.0f);
}

float4 ps_silhouette(VS_OUTPUT_SILHOUETTE IN) : SV_TARGET
{
    float alpha = hair_alpha(IN.uv);
    if (alpha <= ALPHA_SOLID) discard;
    return float4(1.0f, 1.0f, 1.0f, alpha);
}

float4 ps_silhouette_transparent(VS_OUTPUT_SILHOUETTE IN) : SV_TARGET
{
    float alpha = hair_alpha(IN.uv);
    if (alpha > ALPHA_SOLID) discard;
    return float4(1.0f, 1.0f, 1.0f, alpha);
}

float4 ps_portrait(VS_OUTPUT IN) : SV_TARGET
{
    float4 color = shade(IN);
    if (color.w <= ALPHA_SOLID) discard;
    color.w = hair_param_0.x == 0.0f ? color.w : 1.0f;
    return color;
}

float4 ps_portrait_transparent(VS_OUTPUT IN) : SV_TARGET
{
    float4 color = shade(IN);
    if (color.w > ALPHA_SOLID) discard;
    return color;
}

float4 ps_fade(VS_OUTPUT IN) : SV_TARGET
{
    float4 color = shade(IN);
    return float4(lerp(color.xyz, FadeColor.xyz, FadeColor.w), color.w * Transparency);
}

technique pbr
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
        DepthBias = -2.0f;
        SlopeScaleDepthBias = -0.01f;
        VertexShader = compile vs_5_0 vs_main();
        PixelShader = compile ps_5_0 ps_main();
    }
}

technique afterPfx
{
    pass p0
    {
        AlphaBlendEnable = true;
        SrcBlend = SrcAlpha;
        DestBlend = InvSrcAlpha;
        ColorWriteEnable = 7;
        ZEnable = true;
        ZWriteEnable = false;
        CullMode = None;
        VertexShader = compile vs_5_0 vs_main();
        PixelShader = compile ps_5_0 ps_after_pfx();
    }
}

technique afterPfxDepth
{
    pass p0
    {
        AlphaBlendEnable = true;
        SrcBlend = One;
        DestBlend = One;
        BlendOp = Min;
        ColorWriteEnable = 1;
        ZEnable = true;
        ZWriteEnable = false;
        CullMode = None;
        VertexShader = compile vs_5_0 vs_main();
        PixelShader = compile ps_5_0 ps_after_pfx_depth();
    }
}

technique silhouette
{
    pass p0
    {
        AlphaBlendEnable = false;
        SrcBlend = SrcAlpha;
        DestBlend = InvSrcAlpha;
        ColorWriteEnable = 7;
        ZEnable = true;
        ZWriteEnable = true;
        CullMode = None;
        VertexShader = compile vs_5_0 vs_silhouette();
        PixelShader = compile ps_5_0 ps_silhouette();
    }
    pass p1
    {
        AlphaBlendEnable = true;
        SrcBlend = SrcAlpha;
        DestBlend = InvSrcAlpha;
        ColorWriteEnable = 7;
        ZEnable = true;
        ZWriteEnable = false;
        CullMode = None;
        VertexShader = compile vs_5_0 vs_silhouette();
        PixelShader = compile ps_5_0 ps_silhouette_transparent();
    }
}

technique portrait
{
    pass p0
    {
        AlphaBlendEnable = false;
        SrcBlend = SrcAlpha;
        DestBlend = InvSrcAlpha;
        ColorWriteEnable = 7;
        ZEnable = true;
        ZWriteEnable = true;
        CullMode = None;
        VertexShader = compile vs_5_0 vs_main();
        PixelShader = compile ps_5_0 ps_portrait();
    }
    pass p1
    {
        AlphaBlendEnable = true;
        SrcBlend = SrcAlpha;
        DestBlend = InvSrcAlpha;
        ColorWriteEnable = 7;
        ZEnable = true;
        ZWriteEnable = false;
        CullMode = None;
        VertexShader = compile vs_5_0 vs_main();
        PixelShader = compile ps_5_0 ps_portrait_transparent();
    }
}

technique simplecloth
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
        DepthBias = -2.0f;
        SlopeScaleDepthBias = -0.01f;
        VertexShader = compile vs_5_0 vs_cloth();
        PixelShader = compile ps_5_0 ps_main();
    }
}

technique afterPfx_simplecloth
{
    pass p0
    {
        AlphaBlendEnable = true;
        SrcBlend = SrcAlpha;
        DestBlend = InvSrcAlpha;
        ColorWriteEnable = 7;
        ZEnable = true;
        ZWriteEnable = false;
        CullMode = None;
        VertexShader = compile vs_5_0 vs_cloth();
        PixelShader = compile ps_5_0 ps_after_pfx();
    }
}

technique afterPfxDepth_simplecloth
{
    pass p0
    {
        AlphaBlendEnable = true;
        SrcBlend = One;
        DestBlend = One;
        BlendOp = Min;
        ColorWriteEnable = 1;
        ZEnable = true;
        ZWriteEnable = false;
        CullMode = None;
        VertexShader = compile vs_5_0 vs_cloth();
        PixelShader = compile ps_5_0 ps_after_pfx_depth();
    }
}

technique fade
{
    pass p0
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
    pass p1
    {
        AlphaBlendEnable = true;
        SrcBlend = SrcAlpha;
        DestBlend = InvSrcAlpha;
        ZEnable = true;
        ZWriteEnable = false;
        CullMode = None;
        VertexShader = compile vs_5_0 vs_main();
        PixelShader = compile ps_5_0 ps_fade();
    }
}
