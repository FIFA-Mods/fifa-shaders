// hdr_pitch.fx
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
    MaxAnisotropy = 8;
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

Texture2D diffuseTexture;

SamplerState diffuseTextureSampler = sampler_state
{
    MinFilter = Anisotropic;
    MagFilter = Linear;
    MipFilter = Linear;
    AddressU = Wrap;
    AddressV = Wrap;
    MaxAnisotropy = 8;
};

Texture2D alphamask;

SamplerState alphamaskSampler = sampler_state
{
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = Linear;
    AddressU = Wrap;
    AddressV = Wrap;
};

Texture2D normalMap;

SamplerState normalMapSampler = sampler_state
{
    MinFilter = Anisotropic;
    MagFilter = Linear;
    MipFilter = Linear;
    AddressU = Wrap;
    AddressV = Wrap;
    MaxAnisotropy = 8;
};

Texture2D pitchLinesMap;

SamplerState pitchLinesMapSampler = sampler_state
{
    MinFilter = Anisotropic;
    MagFilter = Linear;
    MipFilter = Linear;
    AddressU = Mirror;
    AddressV = Mirror;
    MaxAnisotropy = 8;
};

SamplerState pitchLinesMapTestSampler = sampler_state
{
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = Linear;
    AddressU = Mirror;
    AddressV = Mirror;
    MipMapLodBias = 2.0f;
};

Texture2D wetnessMap;

int useRadiosity = 0;

Texture2D irradianceTexture;
TextureCube envDiffuseTexture;
TextureCube cubicEnvMap;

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
Buffer<float4> in_sh_data;    // not used, real type unknown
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

float lgtMap_useDynamicEncoding : global = 1.0f;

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

Texture2D noiseTexture;

// spray of the referee (the original only tells the size: 24 bytes)
struct SPRAY_CONSTANTS
{
    uint numLines;
    float radius;
    float3 color;
    float intensity;
};
StructuredBuffer<SPRAY_CONSTANTS> sprayConstants;

// a line with up to eight points (the original only tells the size: 88 bytes)
struct SPRAY_LINE
{
    uint numPoints;
    float strength;
    float2 low;             // box around the points
    float2 high;
    float2 points[8];
};
StructuredBuffer<SPRAY_LINE> sprayLines;

float2 pitch_size = { 0.00019047619f, 0.00029411764f };

cbuffer XTransform
{
    float4 camera_info;
};

cbuffer VSUniforms < string MATERIAL = "true"; >
{
    float4 pitch_grassColor = { 1.0f, 1.0f, 0.0f, 1.0f };
    float4 pitch_grassColor2 = { 1.0f, 0.0f, 0.0f, 1.0f };
    float4 pitch_desaturateFar = { 0.5f, 0.25f, 0.0f, 0.0f };
    float3 PITCH_BUMP_DIRT_COLOR_TILES = { 28.0f, 18.0f, 8.0f };
    float pitch_detailTiling = 1.0f;
};

cbuffer PSUniforms
{
    float4 pitch_dirtColor = { 0.2f, 0.2f, 0.0f, 1.0f };
    float4 pitch_snowColor = { 0.5f, 0.5f, 0.5f, 1.0f };
    float4 pitch_lineColor = { 1.0f, 1.0f, 1.0f, 1.0f };
    float pitch_use_dirtmask_sampler = 0.0f;
    float pitch_is_snow = 0.0f;
    float pitch_Intensity = 3.0f;
    float pitch_bumpiness = 0.5f;
    float2 grassroot_AO_range = { 250.0f, 500.0f };
    float grassroot_AO = 0.5f;
    float WetAmount = 0.0f;
};

struct VS_INPUT
{
    float3 position : POSITION0;
    float2 uv : TEXCOORD0;
    float2 uvLightmap : TEXCOORD1;
    float2 uvIrradiance : TEXCOORD2;
};

struct VS_OUTPUT
{
    float4 uv : TEXCOORD0;               // xy = pitch, zw = light map
    float4 uvDetail : TEXCOORD1;         // xy = tiled grass detail, zw = pitch lines (mirrored)
    float3 view : TEXCOORD2;             // direction to the camera in tangent space
    float4 color1 : COLOR0;
    float4 color2 : COLOR1;
    float2 uvIrradiance : TEXCOORD4;
    float3 worldPos : TEXCOORD5;
    float4 position : SV_POSITION;
};

float luminance(float3 c) { return dot(c, float3(0.299f, 0.587f, 0.114f)); }

VS_OUTPUT vs_main(VS_INPUT IN)
{
    VS_OUTPUT OUT;
    OUT.uv = float4(IN.uv, IN.uvLightmap);
    OUT.uvDetail.xy = IN.uv * float2(1.0f, PITCH_BUMP_DIRT_COLOR_TILES.z) * float2(PITCH_BUMP_DIRT_COLOR_TILES.z, pitch_detailTiling) * float2(pitch_detailTiling, 1.51194537f);
    OUT.uvDetail.zw = IN.uv * 2.0f;

    float3 view = EyePt.xyz - IN.position;
    OUT.view = normalize(view.zxy);

    // darker and with less colour far away
    float dist = saturate((length(view) - camera_info.x) * 0.0001f);
    float desat = pow(dist, pitch_desaturateFar.y) * pitch_desaturateFar.x;
    float bright = pow(dist, pitch_desaturateFar.w) * pitch_desaturateFar.z + 1.0f;
    float3 color = pitch_grassColor.xyz * pitch_grassColor.xyz;
    OUT.color1.xyz = lerp(color, luminance(color), desat) * bright;
    OUT.color1.w = pitch_grassColor.w;
    color = pitch_grassColor2.xyz * pitch_grassColor2.xyz;
    OUT.color2.xyz = lerp(color, luminance(color), desat) * bright;
    OUT.color2.w = pitch_grassColor2.w;
    OUT.uvIrradiance = IN.uvIrradiance;
    OUT.worldPos = IN.position;
    OUT.position = mul(float4(IN.position, 1.0f), WorldViewProjection);
    return OUT;
}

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
    float2 pos = worldPos.xz;
    float2 halfSize = flatshadow_QUAD_LENGTH * float2(25.0f, 18.0f);
    float2 shadow = 1.0f;
    bool inside = !any(abs(pos) > halfSize);
    [branch] if (inside)
    {
        // FXC folds the repeated check and reuses halfSize instead of emitting a mad.
        float2 offset = 0.0f;
        [branch] if (inside)
            offset = halfSize;
        float2 size = flatshadow_QUAD_LENGTH * float2(50.0f, 36.0f);
        pos = offset + pos;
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

// spray of the referee: 0..1
float spray_amount(float2 pos)
{
    SPRAY_CONSTANTS spray = sprayConstants[0];
    float amount = 0.0f;
    for (uint i = 0; i < spray.numLines; i++)
    {
        SPRAY_LINE line_ = sprayLines[i];
        float2 low = line_.low - spray.radius;
        float2 high = spray.radius + line_.high;
        float2 fromLow = pos - low;
        float2 fromHigh = high - pos;
        [branch] if (line_.strength > 0.0f && min(fromLow.x, fromLow.y) >= 0.0f && min(fromHigh.x, fromHigh.y) >= 0.0f)
        {
            for (uint j = 0; j < line_.numPoints - 1; j++)
            {
                // distance from the part of the line between two points
                float2 start = line_.points[j];
                float2 dir = line_.points[j + 1] - start;
                float2 nearest = start + dir * saturate(dot(pos - start, dir) / dot(dir, dir));
                float dist = length(pos - nearest);
                amount = max(amount, (1.0f - saturate(dist / spray.radius)) * line_.strength);
            }
        }
    }
    return amount;
}

float4 ps_main(VS_OUTPUT IN) : SV_TARGET
{
    // grass colour: blend the two grass colours by normal map and view direction
    float4 detail = diffuseTexture.Sample(diffuseTextureSampler, IN.uvDetail.xy);
    float4 material = normalMap.Sample(Sampler_AnisoWrap, IN.uv.xy);     // xy = normal, z = 1 - snow, w = clean parts
    float3 n = float3(material.yx * 2.0f - 1.0f, 0.5f);
    float bump = dot(n, IN.view + float3(0.0f, 0.4f, 0.0f)) * pitch_bumpiness;
    float3 color = lerp(IN.color2.xyz, IN.color1.xyz, bump) * detail.x;

    // pitch lines, below the detail level 3 only one sample
    float3 lineColor = pitch_lineColor.xyz * pitch_lineColor.xyz;
    [branch] if (hwLevelOfDetails < 3)
        color += pitchLinesMap.Sample(pitchLinesMapSampler, IN.uvDetail.zw).x * pitch_lineColor.w * lineColor;
    else
    {
        float2 dx = ddx(IN.uvDetail.zw);
        float2 dy = ddy(IN.uvDetail.zw);
        float amount = 0.0f;
        for (int y = 0; y < 3; y++)
            [unroll] for (int x = 0; x < 3; x++)
                amount += pitchLinesMap.SampleGrad(pitchLinesMapSampler, IN.uvDetail.zw + dx * x * 0.6f + dy * y * 0.6f, dx, dy).x;
        color += amount * pitch_lineColor.w / 9.0f * lineColor;
    }

    [branch] if (pitchSprayEnabled > 0)
    {
        [branch] if (!bakingLightprobe)
        {
            // less on the bright parts of the grass
            float amount = spray_amount(IN.worldPos.xz);
            float4 spray = float4(sprayConstants[0].color, amount * lerp(1.0f, 0.5f, detail.x) * sprayConstants[0].intensity);
            spray *= spray;
            color = lerp(color, spray.xyz, spray.w);
        }
    }

    color *= noiseTexture.Sample(Sampler_LinearWrap, IN.uvDetail.zw).x;

    // dirt
    float clean;
    float3 dirt;
    [branch] if (pitch_use_dirtmask_sampler > 0.5f)
    {
        clean = alphamask.Sample(alphamaskSampler, IN.uv.xy).x;
        dirt = lerp(pitch_dirtColor.xyz, pitch_snowColor.xyz, pitch_is_snow);
    }
    else
    {
        clean = material.w;
        dirt = pitch_dirtColor.xyz;
    }
    dirt *= dirt;
    dirt *= detail.w;
    color = lerp(dirt, color * pitch_Intensity, clean);

    // snow, or puddles where the pitch is wet
    float snowAmount = (1.0f - material.z) * (1.0f - pitch_use_dirtmask_sampler);
    float3 snow = pitch_snowColor.xyz * pitch_snowColor.xyz;
    float wet = min((WetAmount - wetnessMap.Sample(Sampler_LinearWrap, IN.uv.xy).x) * pitch_is_snow, 1.0f);
    snowAmount = saturate(snowAmount + clean * wet * 0.25f);
    color = lerp(color, detail.w * snow, snowAmount);

    // light maps: lmKeyLgtMap xyz = baked light, w = how much light of the sun arrives
    float3 indirect;
    [branch] if (useRadiosity)
        indirect = irradianceTexture.Sample(Sampler_AnisoWrap, IN.uvIrradiance).xyz * lgtMap_blendParams.y;
    else
    {
        float4 ambientMap = lmAmbientMap.Sample(Sampler_AnisoWrap, IN.uv.zw);
        ambientMap.xyz *= 1.0f / max(ambientMap.w, 0.0001f);
        ambientMap.xyz *= ambientMap.xyz;
        indirect = ambientMap.xyz * lgtMap_blendParams.w;
    }
    float4 key = lmKeyLgtMap.Sample(Sampler_AnisoWrap, IN.uv.zw);
    key *= key;
    key.xyz *= 2.0f;
    float NdotL = max(normalize(-sun_direction.xyz).y, 0.0f);
    float3 direct = sun_direction.w * sun_color.xyz * sun_color.w * key.w * NdotL + key.xyz;
    [branch] if (!bakingLightprobe)
    {
        float2 shadow = flat_shadow(IN.worldPos);
        direct *= shadow.x;
        indirect *= shadow.y;
    }
    float3 light = indirect + direct;
    light = useRadiosity ? light : tint_light(light);

    float4 result;
    result.xyz = color * light;
    result.w = 0.0f;

    // darker between the blades of grass near the camera
    float dist = length(IN.worldPos - EyePt.xyz);
    float ao = lerp(grassroot_AO, 1.0f, saturate((dist - grassroot_AO_range.x) / (grassroot_AO_range.y - grassroot_AO_range.x)));
    ao = bakingLightprobe > 0 ? 1.0f : ao;
    result.xyz *= ao;

    // debug views, the bits select what is visible
    if (debug & 1)
    {
        if (debug == 3)
            result.xyz = color;
        else
        {
            result.xyz = 0.0f;
            if (debug & 4) result.xyz += direct;
            if (debug & 16) result.xyz += indirect;
            if (debug & 2) result.xyz *= color;
        }
    }
    return result;
}

technique pitch_singleshadow
{
    pass P0
    {
        AlphaBlendEnable = false;
        ZEnable = true;
        ZWriteEnable = true;
        CullMode = CW;
        VertexShader = compile vs_5_0 vs_main();
        PixelShader = compile ps_5_0 ps_main();
    }
}
