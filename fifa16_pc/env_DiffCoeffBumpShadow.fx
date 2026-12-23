// env_DiffCoeffBumpShadow.fx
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
float4 env_mtl_colorCoeff : global = { 0.2f, 0.05f, 0.2f, 1.0f };
float4 env_mtl_specularColor : global = { 1.0f, 1.0f, 1.0f, 1.0f };
float4 env_mtl_glowColor : global = { 0.8f, 0.8f, 0.0f, 1.0f };
float4 env_mix_aux : global = { 1.0f, 1.0f, 0.0f, 0.0f };
float4 env_lgt1_position : global = { 0.0f, 1000.0f, 0.0f, 1.0f };
float4 env_lgt1_colorI : global = { 1.0f, 1.0f, 1.0f, 0.33f };
float4 env_lgt2_position : global = { 1000.0f, 0.0f, 0.0f, 1.0f };
float4 env_lgt2_colorI : global = { 1.0f, 1.0f, 1.0f, 0.33f };

Texture2D diffuseTexture;
Texture2D coeffMap;
Texture2D normalMap;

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

cbuffer FlatShadowCBuff
{
    float flatshadow_intensity;
    float flatindirectshadow_intensity;
    float flatindirectshadow_power;
    float flatshadow_QUAD_LENGTH;
    float4 flatshadow_QuadLengthsLoD;
};

SamplerState Sampler_PitchFlatShadow = sampler_state
{
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = None;
    AddressU = Clamp;
    AddressV = Clamp;
    BorderColor = float4(1.0f, 1.0f, 1.0f, 1.0f);
};

Texture2D PitchFlatShadowTiles;
Texture2D PitchFlatIndirectShadowTiles;

struct SHADOW_QUAD
{
    uint tile;              // 255 = no shadow
    uint lod;
};
StructuredBuffer<SHADOW_QUAD> PitchFlatShadowQuadBuffer;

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
    float4 tangent : TANGENT0;
    float4 binormal : BINORMAL0;
    float2 uv : TEXCOORD0;
    float2 uvLightmap : TEXCOORD1;
    float2 uvIrradiance : TEXCOORD2;
};

struct VS_OUTPUT
{
    float2 uv : TEXCOORD0;
    float4 worldPos : TEXCOORD1;
    float3 view : TEXCOORD2;           // not normalized
    float3 binormal : TEXCOORD4;
    float3 tangent : TEXCOORD5;
    centroid float2 uvLightmap : TEXCOORD6;
    centroid float2 uvIrradiance : TEXCOORD9;
    float4 shadowPos : TEXCOORD8;
    float3 normal : TEXCOORD3;
    float4 position : SV_POSITION;
};

VS_OUTPUT vs_main(VS_INPUT IN)
{
    VS_OUTPUT OUT;
    float4 pos = float4(IN.position, 1.0f);
    OUT.uv = IN.uv;
    OUT.worldPos = mul(pos, World);
    OUT.view = EyePt.xyz - OUT.worldPos.xyz;
    OUT.binormal = normalize(mul(IN.binormal.xyz, (float3x3)World));
    OUT.tangent = normalize(mul(IN.tangent.xyz, (float3x3)World));
    OUT.uvLightmap = IN.uvLightmap;
    OUT.uvIrradiance = IN.uvIrradiance;
    OUT.shadowPos = OUT.worldPos;
    OUT.normal = normalize(mul(IN.normal.xyz, (float3x3)World));
    OUT.position = mul(pos, WorldViewProjection);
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

// colours the light: lgtMap_shadowColour in dark areas, lgtMap_highlightColour in bright ones
float3 tint_light(float3 light)
{
    float bright = saturate(dot(light, float3(0.299f, 0.587f, 0.114f)) + lgtMap_colourParams.x - 0.5f);
    float3 tint = lerp(lgtMap_shadowColour.xyz, lgtMap_highlightColour.xyz, bright);
    return max(lerp(light, light * tint, lgtMap_colourParams.y), 0.0f);
}

// shadow on the pitch: x = for the sun, y = for the light from all sides, 1 = no shadow
// The pitch has 50 x 36 quads, every quad uses one of the 8 x 8 tiles of the shadow textures.
float2 flat_shadow(float3 worldPos)
{
    static const float2 border[4] = { float2(1.0f / 128.0f, 126.0f / 128.0f), float2(1.0f / 256.0f, 254.0f / 256.0f), float2(0.0f, 1.0f), float2(0.0f, 1.0f) };
    // point on the ground that has the same shadow
    float2 pos = -worldPos.y / sun_direction.y * sun_direction.xz + worldPos.xz;
    float2 size = flatshadow_QUAD_LENGTH * float2(50.0f, 36.0f);
    float2 halfSize = size * 0.5f;
    float2 shadow = 1.0f;
    bool inside = !any(abs(pos) > halfSize);
    [branch] if (inside)
    {
        // FXC folds the repeated check and reuses halfSize instead of emitting a mad.
        float2 offset = 0.0f;
        [branch] if (inside)
            offset = halfSize;
        pos += offset;
        uint2 cell = (uint2)(pos / size * float2(50.0f, 36.0f));
        SHADOW_QUAD quad = PitchFlatShadowQuadBuffer[cell.y * 50 + cell.x];
        [branch] if (quad.tile != 255)
        {
            float quadLength = flatshadow_QuadLengthsLoD[quad.lod];
            float2 tile = float2(quad.tile % 8, quad.tile / 8);
            float2 nextTile = tile + 1.0f;
            float2 uv = frac(pos / quadLength) * border[quad.lod].y + border[quad.lod].x;
            uv = (tile + uv) * 0.125f;
            float2 low = tile * 0.125f + 1.0f / 4096.0f;
            float2 high = nextTile * 0.125f - 1.0f / 4096.0f;
            uv = min(max(uv, low), high);
            shadow.x = 1.0f - PitchFlatShadowTiles.SampleLevel(Sampler_PitchFlatShadow, uv, 0.0f).x * flatshadow_intensity;
            shadow.y = 1.0f - PitchFlatIndirectShadowTiles.SampleLevel(Sampler_PitchFlatShadow, uv, 0.0f).x * flatindirectshadow_intensity;
        }
    }
    return shadow;
}

float4 ps_textured(VS_OUTPUT IN) : SV_TARGET
{
    float2 shadow = flat_shadow(IN.shadowPos.xyz);
    float3 v = normalize(IN.view);
    // the original uses the two channels swapped here, see ps_pbr
    float3 bump;
    bump.xy = (normalMap.Sample(Sampler_LinearWrap, IN.uv).yx * 2.0f - 1.0f) * env_mix_aux.x;
    bump.z = 1.0f;
    bump = normalize(bump);
    float3 n = normalize(mul(bump, float3x3(IN.tangent, IN.binormal, IN.normal)));
    float4 color = diffuseTexture.Sample(Sampler_AnisoWrap, IN.uv);
    color.xyz *= color.xyz;
    clip(color.w - 1.0f / 16.0f);
    float3 albedo = color.xyz * env_mtl_brightness;

    // coeffMap: x = specular, y = roughness (inverted), z = metallic, w = glow
    float4 coeff = coeffMap.Sample(Sampler_LinearWrap, IN.uv);
    coeff.y = square(1.0f - coeff.y);
    coeff *= env_mtl_colorCoeff;
    float3 f0 = lerp(0.16f * coeff.x * coeff.x, albedo, coeff.z);
    float rough = max(coeff.y, 0.01f);

    // light maps: lmKeyLgtMap xyz = baked light, w = how much light of the sun arrives
    float4 key = lmKeyLgtMap.Sample(Sampler_AnisoWrap, IN.uvLightmap);
    key *= key;
    key.xyz *= shadow.x;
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
    key *= float4(2.0f, 2.0f, 2.0f, shadow.x);
    indirect *= shadow.y;
    float3 l = normalize(-sun_direction.xyz);
    // light from all sides gets darker in the dents, up to a distance of 20000 units
    float distance2 = dot(IN.view, IN.view);
    if (distance2 < 20000.0f * 20000.0f)
    {
        float strength = saturate((1.0f - sqrt(distance2) * 0.001f) * env_mix_aux.x);
        indirect *= square(square(dot(bump, normalize(float3(strength * float2(0.2f, 0.8f), 1.0f)))));
    }
    float NdotL = max(dot(n, l), 0.0f);
    float3 direct = sun_direction.w * sun_color.xyz * sun_color.w * key.w * NdotL + key.xyz;
    float3 diffuseAmount = (1.0f - coeff.z) * (1.0f - f0);
    float3 light = indirect * ao + direct;
    light = diffuseAmount * light + coeff.w;

    // reflection of the sun: GGX distribution
    float3 h = normalize(v + l);
    float NdotH = max(dot(n, h), 0.0f);
    float a2 = rough * rough;
    float d = max((NdotH * a2 - NdotH) * NdotH + 1.0f, 0.005f);
    float3 specularLight = a2 / (d * d) * f0 * (1.0f - coeff.w) * sun_direction.w * sun_color.xyz * sun_color.w * key.w;
    light = useRadiosity ? light : tint_light(light);
    float4 result;
    result.xyz = albedo * light + specularLight;
    result.w = saturate(color.w * env_mix_aux.y);
    result.xyz += coeff.w * env_mtl_glowColor.xyz;

    // debug views, the bits select what is visible
    if (debug & 1)
    {
        if (debug == 3)
            result.xyz = albedo;
        else
        {
            float3 diffusePart = 0.0f;
            float3 specularPart = 0.0f;
            if (debug & 4) diffusePart += direct;
            if (debug & 16) diffusePart += indirect * ao;
            if (debug & 8) specularPart += specularLight;
            if (debug & 2) diffusePart *= albedo;
            result.xyz = diffusePart + specularPart;
        }
    }
    return result;
}

float4 ps_pbr(VS_OUTPUT IN) : SV_TARGET
{
    float4 color = diffuseTexture.Sample(Sampler_AnisoWrap, IN.uv);
    color.xyz *= color.xyz;
    clip(color.w - 1.0f / 16.0f);
    float3 albedo = color.xyz;
    float3 bump;
    bump.xy = (normalMap.Sample(Sampler_LinearWrap, IN.uv).xy * 2.0f - 1.0f) * env_mix_aux.x;
    bump.z = 1.0f;
    bump = normalize(bump);
    float3 n = normalize(mul(bump, float3x3(IN.tangent, IN.binormal, IN.normal)));
    float3 ambient = sh_ambient(n);
    float3 light = sun_color.xyz * sun_color.w + ambient;

    // coeffMap: x = specular, z = specular power, w = glow
    float3 coeff = env_mtl_colorCoeff.xzw * coeffMap.Sample(Sampler_LinearWrap, IN.uv).xzw;
    float3 lightAndGlow = coeff.z + light;
    float3 v = normalize(IN.view);
    float3 l = normalize(-sun_direction.xyz);
    float3 h = normalize(l + v);
    float specularAmount = coeff.x * pow(saturate(dot(h, n)), max(coeff.y, 0.0001f)) * (1.0f - coeff.z);
    float3 specularColor = sun_color.xyz * sun_color.w + env_mtl_specularColor.xyz;
    float3 specularLight = specularAmount * specularColor * lightAndGlow;
    float NdotL = max(dot(l, n), 0.0f);
    float3 diffuseLight = sun_color.xyz * sun_color.w * NdotL + ambient;
    float3 result = albedo * diffuseLight + specularLight;
    result += coeff.z * env_mtl_glowColor.xyz;
    return float4(result, saturate(color.w * env_mix_aux.y));
}

technique textured
{
    pass P0
    {
        AlphaBlendEnable = true;
        SrcBlend = SrcAlpha;
        DestBlend = InvSrcAlpha;
        ColorWriteEnable = 7;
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
        AlphaBlendEnable = true;
        SrcBlend = SrcAlpha;
        DestBlend = InvSrcAlpha;
        ColorWriteEnable = 7;
        ZEnable = true;
        ZWriteEnable = true;
        CullMode = CW;
        VertexShader = compile vs_5_0 vs_main();
        PixelShader = compile ps_5_0 ps_pbr();
    }
}
