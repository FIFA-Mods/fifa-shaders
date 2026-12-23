// trophy_glass.fx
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

float opacity = 1.0f;
float refraction_index = 1.52f;
float4 glass_color = { 0.0f, 0.0f, 0.0f, 0.0f };
float4x4 View : View;
float4x4 Projection : Projection;
uint dof_enable = 0;
float dof_mode = 0.0f;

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
    float2 screenUv : TEXCOORD7;
    float3 tangent : TEXCOORD4;
    float3 binormal : TEXCOORD5;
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
    OUT.position = mul(pos, WorldViewProjection);
    OUT.screenUv = (OUT.position.xy / OUT.position.w * 0.5f + 0.5f) * float2(1.0f, -1.0f) + float2(0.0f, 1.0f);
    return OUT;
}

float square(float x) { return x * x; }

// light of one colour, band = cosine lobe divided by pi
float sh_light(float c[9], float basis[9])
{
    static const float band[9] = { 1.0f, 2.0f / 3.0f, 2.0f / 3.0f, 2.0f / 3.0f, 0.25f, 0.25f, 0.25f, 0.25f, 0.25f };
    float light = 0.0f;
    for (int i = 0; i < 9; i++)
        light += c[i] * basis[i] * band[i];
    return light;
}

// ambient light from the direction n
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

// hides the seams between the faces of a blurred cube map
float3 fix_cube_lookup(float3 v, float cubeSize, float lod)
{
    float m = max(max(abs(v.x), abs(v.y)), abs(v.z));
    float scale = 1.0f - exp2(lod) / cubeSize;
    if (abs(v.x) != m) v.x *= scale;
    if (abs(v.y) != m) v.y *= scale;
    if (abs(v.z) != m) v.z *= scale;
    return v;
}

float pow5(float x) { return square(x * x) * x; }

// normalized Blinn-Phong, a = width of the highlight
float highlight_width(float rough) { return square(square(rough * 0.85f + 0.1f)); }

float blinn_phong(float cosine, float a)
{
    return pow(cosine, 2.0f / a - 2.0f) * (1.0f / a);
}

float geometry(float3 n, float3 l, float3 v)
{
    return max(dot(n, l), 0.0f) * 0.25f * max(dot(n, v), 0.0f);
}

// the same as refract() of Cg, eta = 1 / refractive index
float3 refract_ray(float3 i, float3 n, float eta)
{
    float cosI = dot(-i, n);
    float cos2 = 1.0f - eta * eta * (1.0f - cosI * cosI);
    float3 t = eta * i + (eta * cosI - sqrt(abs(cos2))) * n;
    return t * (cos2 > 0.0f);
}

// 0 = sharp, 1 = completely out of focus
float blur_amount(float depth)
{
    float dist = Projection._43 / (-depth - Projection._33);
    float2 coc2 = saturate(-dist * dof_coeff.xy + dof_coeff.zw) * dof_coc;
    float coc = coc2.x + coc2.y;
    float cocPhy = clamp(abs(dof_coeff_phy.x - dof_coeff_phy.y * depth) + dof_coeff_phy.z, 0.0f, dof_coeff_phy.w);
    if (dof_mode == 0.0f)
        coc = cocPhy;
    return min(pow(max(coc - 0.08f, 0.0f) / 0.3f, 0.2f), 1.0f);
}

float4 ps_main(VS_OUTPUT IN) : SV_TARGET
{
    float3 bump;
    bump.xy = (normalMap.Sample(Sampler_LinearWrap, IN.uv).xy * 2.0f - 1.0f) * bumpiness;
    bump.z = 1.0f;
    float3 n = normalize(mul(normalize(bump), float3x3(IN.tangent, IN.binormal, IN.normal)));

    float3 ambient = sh_ambient(n);
    float ao = coeffMap.SampleBias(Sampler_AnisoWrap, IN.uv, 0.0f).z;
    ambient *= ao;

    // coeffMap: x = roughness, z = ambient occlusion, w = metallic
    float3 coeff = coeffMap.Sample(Sampler_LinearWrap, IN.uv).xzw;
    float rough = roughness * coeff.x;
    float metal = metallic * coeff.z;
    float gloss = 1.0f - roughness * coeff.x;

    // the environment: reflected and through the glass
    float3 v = normalize(IN.view);
    float3 r = normalize(reflect(-v, n));
    float lod = sqrt(saturate(rough)) * 4.0f;
    float3 reflection = INDIRECT_SPECULAR_TEXTURE.SampleLevel(INDIRECT_SPECULAR_SAMPLER, fix_cube_lookup(r, 512.0f, lod), lod).xyz;
    float eta = 1.0f / refraction_index;
    float3 t = normalize(refract_ray(v, n, eta));     // points to the viewer, -t = direction behind the glass
    float3 through = INDIRECT_SPECULAR_TEXTURE.SampleLevel(INDIRECT_SPECULAR_SAMPLER, fix_cube_lookup(-t, 512.0f, lod), lod).xyz;
    reflection = lerp(through, reflection, opacity);

    float3 l = normalize(-sun_direction.xyz);
    float3 h = normalize(l + v);
    float VdotH = saturate(dot(h, v));
    float NdotH = max(dot(n, h), 0.0f);
    float a = highlight_width(rough);
    float edge = pow5(1.0f - VdotH);
    float f0 = lerp(metal * 0.76f + 0.04f, metal * 0.9f + 0.1f, gloss);
    reflection *= f0 + (max(gloss, f0) - f0) * edge;
    float3 albedo = glass_color.w * 0.5f * glass_color.xyz;
    reflection *= lerp(1.0f, albedo, metal);
    float occlusion = ao * coeff.y;
    float fresnel = f0 + (1.0f - f0) * edge;
    float diffuseAmount = 1.0f - fresnel;
    float3 indirect = diffuseAmount * albedo * ambient + reflection * occlusion;

    // sun
    float3 sun = sun_color.xyz * sun_color.w;
    float NdotL = max(dot(n, l), 0.0f);
    float3 specularLight = fresnel * (blinn_phong(NdotH, a) * sun) * geometry(n, l, v);
    float3 diffuseLight = sun * NdotL;
    // the original multiplies the reflection twice with the sun colour if the material is no metal
    specularLight *= lerp(sun, albedo, metal);
    // shadows: the stadium map covers 14000 x 14000 units around the centre
    float shadow = square(square(coverageMap.Sample(Sampler_LinearClamp, float3(IN.worldPos.zx / 14000.0f + 0.5f, 1.0f)).w));
    specularLight *= shadow * coeff.y;
    diffuseLight *= shadow;
    float3 direct = diffuseAmount * albedo * diffuseLight + specularLight;
    diffuseLight *= diffuseAmount;
    float3 result = indirect + direct;

    // sun light that shines through the glass from behind
    float3 backLight = sun * blinn_phong(max(dot(t, l), 0.0f), highlight_width(1.0f - eta));
    backLight *= geometry(n, -l, -t);
    result += backLight * (glass_color.xyz * glass_color.w) * shadow;

    // debug views, the bits select what is visible
    if (debug & 1)
    {
        float3 diffusePart = 0.0f;
        float3 specularPart = 0.0f;
        if (debug & 4) diffusePart += diffuseLight;
        if (debug & 16) diffusePart += diffuseAmount * ambient;
        if (debug & 8) specularPart += specularLight;
        if (debug & 32) specularPart += occlusion * reflection;
        if (debug & 2) diffusePart *= albedo;
        result = diffusePart + specularPart;
        if (debug == 3) result = albedo;
    }

    // the picture behind the glass, moved by the refraction
    float3 bend = normalize(refract_ray(IN.view, n, eta));
    float2 uv = IN.screenUv - mul(bend, (float3x3)View).xy * 0.1f;
    float3 behind = frame_buffer_texture.Sample(Sampler_LinearClamp, uv).xyz;
    float alpha = dof_enable ? sqrt(1.0f - blur_amount(IN.position.z)) : 1.0f;
    return float4(lerp(behind, result, opacity), alpha);
}

technique basic_unskinned_pbl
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
        PixelShader = compile ps_5_0 ps_main();
    }
}
