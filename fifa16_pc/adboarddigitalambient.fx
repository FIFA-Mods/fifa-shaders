// adboarddigitalambient.fx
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
    MaxAnisotropy = 4;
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
float env_mtl_brightness : global = 1.0f;

Texture2D diffuseTexture;

cbuffer LightmapEnvironment
{
    float4 lgtmap_param_1 = { 1.0f, 1.0f, 1.0f, 1.0f };
    float4 lgtMap_shadowColour = { 1.0f, 1.0f, 1.0f, 1.0f };
    float4 lgtMap_highlightColour = { 1.0f, 1.0f, 1.0f, 1.0f };
    float4 lgtMap_blendParams = { 0.2f, 1.0f, 1.0f, 1.0f };
    float2 lgtMap_colourParams = { 0.5f, 0.0f };
    float lgtMap_minDirect = 0.0f;
};

Texture2D lmAmbientMap;
Texture2D lmKeyLgtMap;
Texture2D lmBasisMap;

float4 PixelOutputConstants = { 1.0f, 1.0f, 1.0f, 1.0f };

Texture2D incandescenceMap;

int useRadiosity = 0;

Texture2D irradianceTexture;
Texture2D occlusionMap_dry;
Texture2D occlusionMap_wet;

int lightmap_shader_debug = 0;
int lightmap_is_ao = 0;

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

cbuffer StadiumAdboardCB
{
    float4 adboard_scroll = { 0.0f, 0.0f, 0.0f, 0.0f };
    float2 adboard_fade = { 1.0f, 1.0f };
    float adboard_numrows = 16.0f;
    float adboard_nummeshesperboard = 1.0f;
    float4 adboardflashuv = { 0.0f, 0.0f, 0.0f, 0.0f };
};

float3 adboard_ledintensity : global = { 1.0f, 0.5f, 0.05f };
float metallic = 0.0f;
float roughness = 1.0f;
float min_roughness = 0.0f;
float specular = 1.0f;
float bumpiness = 1.0f;
float aoScale = 1.0f;
float fakeAOScale = 1.0f;
float4 primeSpecColor;
float fake_ao;
float sh_strength = 1.0f;
float static_indirect_strength = 0.0f;

struct VS_INPUT
{
    float3 position : POSITION0;
    float4 normal : NORMAL0;
    float2 uv : TEXCOORD0;
    float2 uvLightmap : TEXCOORD1;
    float2 uvIrradiance : TEXCOORD2;
};

struct VS_OUTPUT
{
    float4 uv : TEXCOORD0;          // xy = picture, zw = pattern of the LEDs
    centroid float2 uvLightmap : TEXCOORD6;
    centroid float2 uvIrradiance : TEXCOORD9;
    float3 normal : TEXCOORD3;
    float4 position : SV_POSITION;
};

VS_OUTPUT vs_main(VS_INPUT IN)
{
    VS_OUTPUT OUT;
    float4 pos = float4(IN.position, 1.0f);
    // adboardflashuv: 1 / x and y = scale, z = offset, w = number of rows
    float x = IN.uv.x * (1.0f / adboardflashuv.x) + adboardflashuv.z;
    float2 y = IN.uv.y * adboardflashuv.wy;
    OUT.uv.xy = float2(x, y.y) + adboard_scroll.zw;
    OUT.uv.zw = float2(IN.uv.x, y.x) * float2(36.0f, 6.0f);
    OUT.uvLightmap = IN.uvLightmap;
    OUT.uvIrradiance = IN.uvIrradiance;
    OUT.normal = normalize(mul(IN.normal.xyz, (float3x3)World));
    OUT.position = mul(pos, WorldViewProjection);
    return OUT;
}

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

// adboard_ledintensity: x = picture, y = light from outside, z = pattern of the LEDs without a picture
float3 led_board(float3 picture, float3 light, float2 uv)
{
    picture *= adboard_fade.x;
    picture *= adboard_fade.y;
    float3 led = incandescenceMap.Sample(Sampler_AnisoWrap, uv).xyz;
    led *= led;
    float3 color = picture * (led * adboard_ledintensity.x) * (light * adboard_ledintensity.y + led) + led * adboard_ledintensity.z;
    return color * color;
}

float4 ps_textured(VS_OUTPUT IN) : SV_TARGET
{
    float3 color = diffuseTexture.Sample(Sampler_AnisoWrap, IN.uv.xy).xyz;
    float3 albedo = color * color * env_mtl_brightness;

    // light maps: lmKeyLgtMap xyz = baked light, w = how much light of the sun arrives
    float4 key = lmKeyLgtMap.Sample(Sampler_AnisoWrap, IN.uvLightmap);
    key *= key;
    key.xyz *= 2.0f;
    float4 ambientMap = lmAmbientMap.Sample(Sampler_AnisoWrap, IN.uvLightmap);
    ambientMap.xyz *= 1.0f / max(ambientMap.w, 0.0001f);
    ambientMap.xyz *= ambientMap.xyz;
    float ao = lightmap_is_ao ? ambientMap.x : 1.0f;
    ao = useRadiosity ? ao : 1.0f;
    float3 indirect;
    [branch] if (useRadiosity)
        indirect = irradianceTexture.Sample(Sampler_AnisoWrap, IN.uvIrradiance).xyz * lgtMap_blendParams.y;
    else
        indirect = ambientMap.xyz * lgtMap_blendParams.w;
    float3 light = indirect * ao + key.xyz;
    float3 l = normalize(-sun_direction.xyz);
    float NdotL = max(dot(IN.normal, l), 0.0f);
    float3 direct = sun_direction.w * sun_color.xyz * sun_color.w * key.w * NdotL + key.xyz;
    float4 result;
    result.xyz = led_board(albedo, light, IN.uv.zw);
    result.w = 1.0f;

    // debug views, the bits select what is visible
    if (debug & 1)
    {
        if (debug == 3)
            result.xyz = albedo;
        else
        {
            result.xyz = 0.0f;
            if (debug & 4) result.xyz += direct;
            if (debug & 16) result.xyz += indirect * ao;
            if (debug & 2) result.xyz *= albedo;
        }
    }
    return result;
}

float4 ps_pbr(VS_OUTPUT IN) : SV_TARGET
{
    float3 light = sh_ambient(IN.normal) + sun_color.xyz * sun_color.w;
    float3 color = diffuseTexture.Sample(Sampler_AnisoWrap, IN.uv.xy).xyz;
    return float4(led_board(color * color, light, IN.uv.zw), 1.0f);
}

technique textured
{
    pass P0
    {
        AlphaBlendEnable = false;
        ZEnable = true;
        ZWriteEnable = true;
        CullMode = CW;
        VertexShader = compile vs_5_0 vs_main();
        PixelShader = compile ps_5_0 ps_textured();
    }
}

technique pbr
{
    pass P0
    {
        AlphaBlendEnable = false;
        ZEnable = true;
        ZWriteEnable = true;
        CullMode = CW;
        VertexShader = compile vs_5_0 vs_main();
        PixelShader = compile ps_5_0 ps_pbr();
    }
}
