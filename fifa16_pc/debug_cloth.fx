// debug_cloth.fx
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

float4 PixelOutputConstants = { 1.0f, 1.0f, 1.0f, 1.0f };

Texture2D jersey_albedo_texture;

SamplerState jersey_albedo_sampler = sampler_state
{
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = Linear;
    AddressU = Clamp;
    AddressV = Clamp;
};

Texture2D jersey_normal_texture;

SamplerState jersey_normal_sampler = sampler_state
{
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = Linear;
    AddressU = Clamp;
    AddressV = Clamp;
};

Texture2D jersey_spec_texture;

SamplerState jersey_spec_sampler = sampler_state
{
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = Linear;
    AddressU = Clamp;
    AddressV = Clamp;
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

float4x4 WorldViewProjection;
float4x4 World;
float4x4 ViewProjection;
float4 Eye;
float scale;
int albedo_enable;
int normal_enable;
int spec_enable;
float4 secondSpecColor;

struct VS_INPUT
{
    float3 position : POSITION0;
    float2 uv : TEXCOORD0;
    float3 normal : NORMAL0;
};

struct VS_OUTPUT
{
    float2 uv : TEXCOORD0;
    float3 view : TEXCOORD1;
    float4 position : SV_POSITION;
    float3 normal : NORMAL0;
};

VS_OUTPUT vs_main(VS_INPUT IN)
{
    VS_OUTPUT OUT;
    OUT.uv = float2(IN.uv.x, 1.0f - IN.uv.y);
    float4 worldPos = mul(float4(IN.position * scale, 1.0f), World);
    OUT.view = normalize(Eye.xyz - worldPos.xyz);
    OUT.position = mul(worldPos, ViewProjection);
    OUT.normal = mul(IN.normal, (float3x3)World);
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
    float scale = 1.0f - exp2(lod) / cubeSize;
    float m = max(max(abs(v.x), abs(v.y)), abs(v.z));
    if (abs(v.x) != m) v.x *= scale;
    if (abs(v.y) != m) v.y *= scale;
    if (abs(v.z) != m) v.z *= scale;
    return v;
}

// Oren-Nayar diffuse for rough fabric
float oren_nayar(float3 n, float3 v, float3 l, float2 cosines, float rough)
{
    float s2 = rough * rough;
    float2 ab = float2(1.0f, 0.0f) + float2(-0.5f, 0.45f) * (s2 / (s2 + float2(0.33f, 0.09f)));
    float2 c = min(cosines, 1.0f);
    float2 s = 1.0f - c * c;
    float sines = sqrt(s.x * s.y);
    float3 lightDir = normalize(l - c.x * n);
    float3 viewDir = normalize(v - c.y * n);
    return ab.x + ab.y * (saturate(dot(lightDir, viewDir)) * sines / max(max(c.x, c.y), 0.0001f));
}

float4 ps_main(VS_OUTPUT IN) : SV_TARGET
{
    float3 v = normalize(IN.view);
    float3 n = normalize(IN.normal);
    float3 r = normalize(reflect(-v, n));
    float gloss = 1.0f - roughness;

    // reflection of the environment, f0 belongs to a refractive index of 1.6
    float lod = sqrt(saturate(1.0f - gloss)) * 4.0f;
    float3 reflection = INDIRECT_SPECULAR_TEXTURE.SampleLevel(INDIRECT_SPECULAR_SAMPLER, fix_cube_lookup(r, 512.0f, lod), lod).xyz;
    float NdotV = max(dot(v, n), 0.0f);
    float f0 = square((1.6f - 1.0f) / (1.6f + 1.0f));
    float edge = 1.0f - min(NdotV, 1.0f);
    float fresnelEnv = f0 + (0.4f - f0) * (edge * square(edge * edge));
    reflection *= fresnelEnv;

    float3 ambient = sh_ambient(n);
    float3 albedo = jersey_albedo_texture.Sample(jersey_albedo_sampler, IN.uv).xyz;
    float3 indirect = (1.0f - fresnelEnv) * albedo * ambient + reflection * primeSpecColor.xyz;

    // sun: normalized Blinn-Phong, the fresnel is the exponential approximation of (1 - VdotH)^5
    float3 l = normalize(-sun_direction.xyz);
    float3 h = normalize(l + v);
    float VdotH = saturate(dot(v, h));
    float NdotH = max(dot(n, h), 0.0f);
    float fresnel = gloss * 0.1f + (1.0f - gloss * 0.1f) * exp2((-5.5473f * VdotH - 6.98316f) * VdotH);
    float3 diffuseColor = albedo * (1.0f - fresnel);
    float2 cosines = max(float2(dot(n, l), dot(v, n)), 0.0f);
    float geometry = NdotV * cosines.x * 0.25f;
    float diffuse = oren_nayar(n, v, l, cosines, roughness);
    float3 sun = sun_color.xyz * sun_color.w;
    float3 diffuseLight = diffuse * sun;
    float a = square(square(roughness * 0.85f + 0.1f));
    float distribution = 1.0f / a * pow(NdotH, 2.0f / a - 2.0f);
    float3 specularLight = sun * distribution * fresnel * geometry * primeSpecColor.xyz;
    // the original multiplies the reflection twice with the sun colour
    float3 direct = sun * specularLight + diffuseColor * diffuseLight;
    float3 result = direct + indirect;

    // debug views, the bits select what is visible
    if (debug & 1)
    {
        float3 diffusePart = 0.0f;
        float3 specularPart = 0.0f;
        if (debug & 4) diffusePart += diffuseLight;
        if (debug & 16) diffusePart += ambient;
        if (debug & 8) specularPart += specularLight;
        if (debug & 32) specularPart += reflection * primeSpecColor.xyz;
        if (debug & 2) diffusePart *= albedo;
        result = diffusePart + specularPart;
        if (debug == 3)
            result = albedo;
    }
    return float4(result, 0.0f);
}

technique Cloth
{
    pass P0
    {
        AlphaBlendEnable = false;
        ZEnable = true;
        ZWriteEnable = true;
        CullMode = None;
        VertexShader = compile vs_4_1 vs_main();
        PixelShader = compile ps_4_1 ps_main();
    }
}
