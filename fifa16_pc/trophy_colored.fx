// trophy_colored.fx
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
float4 customColorPri : global = { 1.0f, 0.0f, 0.0f, 1.0f };
float4 customColorSec : global = { 0.0f, 1.0f, 0.0f, 1.0f };
float4 customColorTer : global = { 0.0f, 0.0f, 1.0f, 1.0f };

Texture2D diffuseTexture;
Texture2D normalMap;
Texture2D coeffMap;
TextureCube envDiffuseTexture;
TextureCube cubicEnvMap;
TextureCube envSpecTexture;

float lgtMap_useDynamicEncoding : global = 1.0f;

Texture2DArray coverageMap;
Texture2D SkinningTexture;

float4 uvoffset : global = { 0.0f, 0.0f, 0.0f, 0.0f };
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

float4 overlayColor = { 0.0f, 0.0f, 0.0f, 0.0f };
float4 tintcolor = { 1.0f, 1.0f, 1.0f, 1.0f };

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
    float4 position : SV_POSITION;
};

VS_OUTPUT transform(VS_INPUT IN, float2 uv)
{
    VS_OUTPUT OUT;
    float4 pos = float4(IN.position, 1.0f);
    float3 normal = mul(IN.normal.xyz, (float3x3)World);
    float4 worldPos = mul(pos, World);
    float3 tangent = mul(IN.tangent.xyz, (float3x3)World);
    OUT.normal = normal;
    OUT.view = normalize(EyePt.xyz - worldPos.xyz);
    OUT.worldPos = worldPos;
    OUT.uv = uv;
    OUT.tangent = tangent;
    OUT.binormal = cross(normal, tangent);
    OUT.position = mul(pos, WorldViewProjection);
    return OUT;
}

VS_OUTPUT vs_main(VS_INPUT IN)
{
    return transform(IN, IN.uv);
}

VS_OUTPUT vs_uvscroll(VS_INPUT IN)
{
    return transform(IN, IN.uv + uvoffset.xy);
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

// Smith shadowing for one direction
float smith(float cosine, float a2)
{
    return 2.0f / (1.0f + sqrt(1.0f + a2 * (1.0f - cosine * cosine) / (cosine * cosine)));
}

float pow5(float x) { return x * square(x * x); }

// Disney diffuse
float burley(float NdotV, float NdotL, float VdotL, float rough)
{
    float LdotH = sqrt((VdotL + 1.0f) * 0.5f);
    float f90 = 2.0f * LdotH * LdotH * rough - 0.5f;
    float inView = 1.0f + f90 * pow5(1.0f - saturate(NdotV));
    float inLight = 1.0f + f90 * pow5(1.0f - min(NdotL, 1.0f));
    return inLight * inView;
}

// overlayColor: xyz = colour, w = strength (removes the original colour first)
float3 apply_overlay(float3 color)
{
    color = lerp(color, dot(color, float3(0.299f, 0.587f, 0.114f)), overlayColor.w);
    float amount = overlayColor.w * 0.5f;
    return amount * overlayColor.xyz + (1.0f - amount) * color;
}

float4 ps_main(VS_OUTPUT IN) : SV_TARGET
{
    float4 color = diffuseTexture.Sample(Sampler_LinearWrap, IN.uv);
    clip(color.w - 32.0f / 255.0f);

    // shadows: the stadium map covers 14000 x 14000 units around the centre
    float shadow = square(square(coverageMap.Sample(Sampler_LinearClamp, float3(IN.worldPos.zx / 14000.0f + 0.5f, 1.0f)).w));

    float3 bump;
    bump.xy = (normalMap.Sample(Sampler_LinearWrap, IN.uv).xy * 2.0f - 1.0f) * bumpiness;
    bump.z = 1.0f;
    float3 n = normalize(mul(normalize(bump), float3x3(IN.tangent, IN.binormal, IN.normal)));

    // material: x = roughness, y = specular, z = ambient occlusion, w = metallic
    float4 coeff = coeffMap.Sample(Sampler_LinearWrap, IN.uv);
    float3 material = float3(roughness, specular, metallic) * coeff.xyw;
    float rough = min(material.x, 1.0f);
    // the texture contains the amounts of the three colours
    float3x3 colors = float3x3(customColorPri.xyz * customColorPri.xyz,
                               customColorSec.xyz * customColorSec.xyz,
                               customColorTer.xyz * customColorTer.xyz);
    float3 albedo = apply_overlay(mul(color.xyz * color.xyz, colors)) * tintcolor.xyz;
    float3 f0 = lerp(0.16f * material.y * material.y, albedo, material.z);
    float diffuseAmount = max(1.0f - material.z, 0.0f);

    // sun: GGX distribution, Smith shadowing, Schlick fresnel
    float3 l = normalize(-sun_direction.xyz);
    float3 v = normalize(IN.view);
    float3 h = normalize(l + v);
    float rawNdotV = dot(n, v);
    float NdotV = abs(rawNdotV) + 0.00001f;
    float NdotL = max(dot(l, n), 0.0f);
    float NdotH = max(dot(n, h), 0.0f);
    float LdotH = max(dot(l, h), 0.0f);
    float a2 = square(rough * rough);
    float shadowing = smith(NdotL, a2) * smith(NdotV, a2) / (4.0f * NdotV);
    float d = max((NdotH * a2 - NdotH) * NdotH + 1.0f, 0.005f);
    float distribution = a2 / (d * d);
    float3 sun = sun_direction.w * sun_color.xyz * sun_color.w;
    float3 specularLight = distribution * sun * shadowing * shadow;
    float f90 = saturate(dot(f0, 0.33f) * 50.0f);
    float f = 1.0f - LdotH;
    f = square(f * f) * f;
    specularLight *= f0 + (f90 - f0) * f;
    float3 diffuseLight = sun * burley(rawNdotV, NdotL, dot(v, l), rough) * NdotL * diffuseAmount * shadow;

    // ambient light and reflection of the environment
    float3 ambient = sh_ambient(n) * diffuseAmount;
    // the original uses the occlusion also as its own exponent
    float ao = pow(abs(coeffMap.SampleBias(Sampler_AnisoWrap, IN.uv, 0.0f).z), coeff.z);
    float3 r = normalize(reflect(-v, n));
    float lod = sqrt(max(rough, 0.0f)) * 4.0f;
    float3 reflection = INDIRECT_SPECULAR_TEXTURE.SampleLevel(INDIRECT_SPECULAR_SAMPLER, fix_cube_lookup(r, 512.0f, lod), lod).xyz * ao;

    float3 direct = albedo * diffuseLight + specularLight;
    float3 indirect = albedo * (ambient * ao) + reflection * f0;
    float3 result = direct + indirect;

    // debug views, the bits select what is visible
    if (debug & 1)
    {
        float3 diffusePart = 0.0f;
        float3 specularPart = 0.0f;
        if (debug & 4) diffusePart += diffuseLight;
        if (debug & 16) diffusePart += ambient * ao;
        if (debug & 8) specularPart += specularLight;
        if (debug & 32) specularPart += reflection * f0;
        if (debug & 2) diffusePart *= albedo;
        result = diffusePart + specularPart;
        if (debug == 3) result = albedo;
    }
    return float4(result, color.w);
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

technique basic_unskinned_uvscroll
{
    pass P0
    {
        AlphaBlendEnable = true;
        SrcBlend = SrcAlpha;
        DestBlend = InvSrcAlpha;
        ZEnable = true;
        ZWriteEnable = true;
        CullMode = CW;
        VertexShader = compile vs_5_0 vs_uvscroll();
        PixelShader = compile ps_5_0 ps_main();
    }
}
