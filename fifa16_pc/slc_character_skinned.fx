// slc_character_skinned.fx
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
float4x4 ViewInverse : ViewInverse;
float4x4 World : World;
float4x4 WorldViewProjection : WorldViewProjection;
float4 EyePt : EyePt = { 0.0f, 0.0f, 0.0f, 0.0f };
float enableSelfShadowing : global = 0.0f;
float4x4 ViewProjection : ViewProjection;
float4 PixelOutputConstants = { 1.0f, 1.0f, 1.0f, 1.0f };

Texture2D diffuseTexture;
TextureCube envDiffuseTexture;
TextureCube cubicEnvMap;
TextureCube envSpecTexture;
Texture2D normalMap;
Texture2D coeffMap;
Texture2DArray wrinkleMap;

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

Texture2DArray coverageMap;
Texture2D SkinningTexture;

cbuffer LayoutBuffer
{
    float4 layout_rotation_uvs[64];
    float4 layout_colors[64];
};

cbuffer FocusBuffer
{
    float3 focus_point;
    float2 angle_limit;
    float2 sphere_influence;
};

cbuffer SectionInfo
{
    float4 crowdBoundaries;
};

float4 eyePosition = { 0.0f, 0.0f, 0.0f, 0.0f };
float2 fresnelCore_KeyEnv = { 0.3f, 0.1f };
float2 ambientMinDifSpec = { 0.25f, 0.5f };
float ambientMin = 0.15f;

Texture2DArray crowdLightTexture;

SamplerState g_samLinear = sampler_state
{
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = Linear;
    AddressU = Wrap;
    AddressV = Wrap;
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
    float4 position : POSITION0;
    float4 normal : NORMAL0;
    float4 tangent : TANGENT0;
    float2 uv : TEXCOORD0;
    uint4 blendIndices : BLENDINDICES0;
    float4 blendWeight : BLENDWEIGHT0;
    // place and light of the character
    float4 offset : TEXCOORD1;      // w = line in SkinningTexture
    uint4 lightProbe : TEXCOORD2;   // x = index in in_sh_data
    float4 rotation : TEXCOORD3;    // x = sine, y = cosine
};

struct VS_OUTPUT
{
    float4 worldPos : POSITION0;    // w = normal.x
    float4 uv : TEXCOORD3;          // zw = normal.yz
    float4 tangent : TANGENT0;
    uint lightProbe : COLOR2;
    float4 position : SV_POSITION;
};

// around the vertical axis
float3 rotate(float3 v, float2 rotation)
{
    return float3(dot(v.zx, rotation), v.y, dot(float2(v.z, -v.x), rotation.yx));
}

// SkinningTexture has one line per character and three texels per bone
float4x3 bone_matrix(uint bone, uint character)
{
    float3x4 m;
    m[0] = SkinningTexture.Load(int3(bone * 3, character, 0));
    m[1] = SkinningTexture.Load(int3(bone * 3 + 1, character, 0));
    m[2] = SkinningTexture.Load(int3(bone * 3 + 2, character, 0));
    return transpose(m);
}

float4x3 skin_matrix(uint4 index, float4 weight, uint character)
{
    float4x3 m = bone_matrix(index.x, character) * weight.x + bone_matrix(index.y, character) * weight.y
               + bone_matrix(index.z, character) * weight.z + bone_matrix(index.w, character) * weight.w;
    return m / (weight.x + weight.y + weight.z + weight.w);
}

VS_OUTPUT vs_main(VS_INPUT IN)
{
    VS_OUTPUT OUT;
    float4x3 m = skin_matrix(IN.blendIndices, IN.blendWeight, (uint)floor(IN.offset.w));
    float3 position = rotate(mul(float4(IN.position.xyz, 1.0f), m), IN.rotation.xy) + IN.offset.xyz;
    float3 normal = rotate(mul(IN.normal.xyz, (float3x3)m), IN.rotation.xy);
    OUT.worldPos = float4(position, normal.x);
    OUT.uv = float4(IN.uv, normal.yz);
    OUT.tangent.xyz = rotate(mul(IN.tangent.xyz, (float3x3)m), IN.rotation.xy);
    OUT.lightProbe = IN.lightProbe.x;
    OUT.position = mul(float4(position, 1.0f), ViewProjection);
    return OUT;
}

float square(float x) { return x * x; }

float sh_light(float c[9], float basis[9])
{
    static const float band[9] = { 1.0f, 2.0f / 3.0f, 2.0f / 3.0f, 2.0f / 3.0f, 0.25f, 0.25f, 0.25f, 0.25f, 0.25f };
    float light = 0.0f;
    for (int i = 0; i < 9; i++)
        light += c[i] * basis[i] * band[i];
    return light;
}

float3 sh_ambient(uint probe, float3 n)
{
    float r[9], g[9], b[9];
    int i;
    for (i = 0; i < 9; i++)
    {
        r[i] = in_sh_data[probe].r[i];
        g[i] = in_sh_data[probe].g[i];
        b[i] = in_sh_data[probe].b[i];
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

float luminance(float3 c) { return dot(c, float3(0.299f, 0.587f, 0.114f)); }

// lighting in the style of FIFA 14
float4 ps_main(VS_OUTPUT IN) : SV_Target
{
    float3 normal = normalize(float3(IN.worldPos.w, IN.uv.zw));
    float3 binormal = normalize(cross(normal, IN.tangent.xyz));
    float3 bump;
    bump.xy = (normalMap.Sample(Sampler_LinearWrap, IN.uv.xy).xy * 2.0f - 1.0f) * mtl_param_1.y;
    bump.z = 1.0f;
    float3 n = normalize(mul(normalize(bump), float3x3(normalize(IN.tangent.xyz), binormal, normal)));
    float3 v = normalize(eyePosition.xyz - IN.worldPos.xyz);

    // reflection of the environment, blurred at the edges
    float3 r = reflect(-v, n);
    float NdotV = abs(dot(n, v));
    float2 weight = float2(1.0f - NdotV, NdotV);
    weight *= weight;
    weight *= weight;
    float edge = weight.x;
    float lod = edge + saturate(1.01f - mtl_param_2.x * 0.002f);
    float4 envTexture = envDiffuseTexture.SampleLevel(Sampler_LinearClamp, lerp(r, n, edge), lod);
    float3 envSpecular = envTexture.xyz / envTexture.w;
    envSpecular *= saturate((1.0f - envLgt_param_0.y) * (edge + weight.y * fresnelCore_KeyEnv.y) + envLgt_param_0.y);

    // coeffMap: y = specular, z = ambient occlusion
    float2 coeff = coeffMap.Sample(Sampler_LinearWrap, IN.uv.xy).yz;
    float ao = pow(coeff.y, mtl_param_2.z);
    float spec = coeff.x * mtl_param_2.y;
    float2 envScale = ao * envLgt_param_0.wx;
    envSpecular *= envScale.y;

    float3 l = normalize(-keyLgt_param_0.xyz);
    float3 h = normalize(l + v);
    float NdotL = saturate(dot(n, l));
    float NdotH = saturate(dot(h, n));
    envTexture = envDiffuseTexture.SampleLevel(Sampler_LinearClamp, n, 5.0f);
    float3 envDiffuse = envTexture.xyz / envTexture.w;
    envDiffuse = lerp(envDiffuse, luminance(envDiffuse), envLgt_param_1.x);
    float3 keySpecular = keyLgt_param_2.xyz * keyLgt_param_2.w * min(pow(NdotH, mtl_param_2.x), 1.0f);

    // light on the ground at the point where the line in the direction coveragemap_param_0 hits it
    float2 ground = -IN.worldPos.y / coveragemap_param_0.y * coveragemap_param_0.zx + IN.worldPos.zx;
    float4 coverage = coverageMap.Sample(Sampler_LinearClamp, float3(ground / 14000.0f + 0.5f, 1.0f));
    coverage *= coverage;
    float3 keyDiffuse = ao * NdotL * (coverage.xyz * coverage.w) * 2.0f;

    float3 color = diffuseTexture.Sample(Sampler_LinearWrap, IN.uv.xy).xyz;
    float3 albedo = color * color;
    float3 result = (keyDiffuse + (envDiffuse * envScale.x + envLgt_param_1.y)) * albedo + spec * (keySpecular + envSpecular);

    // debug views, the bits select what is visible
    if (debug & 1)
    {
        float3 diffusePart = 0.0f;
        float3 specularPart = 0.0f;
        if (debug & 4) diffusePart += keyDiffuse;
        if (debug & 16) diffusePart += envDiffuse * envScale.x;
        if (debug & 8) specularPart += spec * keySpecular;
        if (debug & 32) specularPart += spec * envSpecular;
        if (debug & 2) diffusePart *= albedo;
        result = diffusePart + specularPart;
        if (debug == 3)
            result = albedo;
    }
    return float4(result, 1.0f);
}

// simple version of the new lighting: no reflections, ambient light from the light probe of the character
float4 ps_pbr(VS_OUTPUT IN) : SV_TARGET
{
    float3 n = normalize(float3(IN.worldPos.w, IN.uv.zw));
    float3 ambient = sh_ambient(IN.lightProbe, n);

    float3 l = normalize(-sun_direction.xyz);
    float3 sun = sun_color.xyz * sun_direction.w * sun_color.w;
    float3 diffuseLight = sun * saturate(dot(l, n));

    // shadows: the stadium map covers 14000 x 14000 units around the centre
    float shadow = square(square(coverageMap.Sample(Sampler_LinearClamp, float3(IN.worldPos.zx / 14000.0f + 0.5f, 1.0f)).w));
    diffuseLight *= shadow;

    // less ambient light on the sides that look away from a point 3000 units above the centre
    float3 up = normalize(float3(0.0f, 3000.0f, 0.0f) - IN.worldPos.xyz);
    ambient *= dot(n, up) * 0.5f + 0.5f;

    float3 color = diffuseTexture.Sample(Sampler_LinearWrap, IN.uv.xy).xyz;
    float3 albedo = color * color;
    float3 result = (diffuseLight + ambient) * albedo;

    // debug views, the bits select what is visible
    if (debug & 1)
    {
        float3 diffusePart = 0.0f;
        if (debug & 4) diffusePart += diffuseLight;
        if (debug & 16) diffusePart += ambient;
        if (debug & 2) diffusePart *= albedo;
        result = diffusePart;
        if (debug == 3)
            result = albedo;
    }
    return float4(result, 0.0f);
}

technique lod0
{
    pass P0
    {
        AlphaBlendEnable = false;
        ColorWriteEnable = 7;
        ZEnable = true;
        ZWriteEnable = true;
        CullMode = CW;
        VertexShader = compile vs_5_0 vs_main();
        PixelShader = compile ps_5_0 ps_main();
    }
}

technique pbr_lod0
{
    pass P0
    {
        AlphaBlendEnable = false;
        ColorWriteEnable = 7;
        ZEnable = true;
        ZWriteEnable = true;
        CullMode = CW;
        VertexShader = compile vs_5_0 vs_main();
        PixelShader = compile ps_5_0 ps_pbr();
    }
}
