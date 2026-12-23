// Grass.fx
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

cbuffer PerStadium < string UNMANAGED = "true"; >
{
    int bakingLightprobe = 0;
    int hwLevelOfDetails = 3;
    int pitchSprayEnabled = 1;
};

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

float lgtMap_useDynamicEncoding : global = 1.0f;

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

cbuffer GrassCBuffer
{
    float4 fadeValues;
    float4 StadiumUVDimensions;
    float4 GrassColor;
    float4 GrassColor2;
    float4 GroundSideColor;
    float4 pitch_dirtColor;
    float4 pitch_snowColor;
    float4 GrassExposure;
    float4 PitchLineColor;
    float4 AoParams;
    float4 SpecParams;
    float4 SunColor;
    float4 ShadowColor;
    float4 floatPatchSize;
    float4 pitch_bumpiness;
    float4 isDynamic;
    float4 lightingFadeValues;
    float4 NetDimensions;
    float4 LightMapBlendParams;
    float WetAmount;
    float PitchIsSnow;
};

cbuffer DynamicMapping
{
    struct
    {
        float4 bounds;
        float4 uvs;
        float4 debugcolor;
    } mappingTable[8];
};

cbuffer DynamicMapIndex
{
    float4 mapTableDimensions;
    int4 mapTableIndex[512];
};

float4 cameraPos : global;
float4 cameraHeightFade : global;

Texture2D tpitchlines;

SamplerState tpitchlinesSampler = sampler_state
{
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = Linear;
    AddressU = Mirror;
    AddressV = Mirror;
};

Texture2D tgrass;
Texture2D tbase;
Texture2D tmow;
Texture2DArray tlightmap;
Texture2D wearmap;
Texture2D dynamicMap;
Texture2D footTexture;
Texture2D GrassCoverageTexture;
Texture2D wetnessMap;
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

struct VS_INPUT
{
    float4 position : POSITION0;         // in the patch of grass
    float4 normal : NORMAL0;
    float4 blade : TEXCOORD0;            // xy = offset from the root, z = 0..1 for shading, w = distance fade where the blade disappears
    float2 patchPos : TEXCOORD1;         // position of the patch on the pitch
};

struct VS_OUTPUT
{
    float4 position : SV_POSITION;
    float4 rootNormal : TEXCOORD0;       // xy = position on the pitch (world x and z), zw = normal.xy / normal.z
    float4 worldPos : TEXCOORD1;         // w = blade.z
};

struct PS_INPUT
{
    float4 position : SV_POSITION;
    float4 rootNormal : TEXCOORD0;
    float4 worldPos : TEXCOORD1;
    bool isFrontFace : SV_ISFRONTFACE;
};

struct VS_INPUT2
{
    float3 position : POSITION0;
    float2 uv : TEXCOORD0;
};

struct VS_OUTPUT2
{
    float4 position : SV_POSITION;
    float4 uv : TEXCOORD0;               // zw = texture, xy = position on the screen (not used)
};

VS_OUTPUT vs_main(VS_INPUT IN)
{
    VS_OUTPUT OUT;
    float3 root = float3(IN.position.x + IN.patchPos.x, IN.position.y, IN.position.z + IN.patchPos.y);

    // mow map: xy = direction, w = condition of the grass (1 = upright, no blades below 0.5)
    float2 uv = (root.xz - StadiumUVDimensions.xy) / (StadiumUVDimensions.zw - StadiumUVDimensions.xy);
    float3 mow = tmow.SampleLevel(Sampler_LinearWrap, float2(uv.y, 1.0f - uv.x), 0.0f).xyw;

    // worn grass lies down
    float bend = 1.0f - mow.z * mow.z;
    float3 down = float3(0.0f, -1.0f, 0.0f) - float3(IN.normal.x, 0.0f, IN.normal.z);
    float3 pos = root + down * (bend * IN.position.y);

    // lower with the distance, every blade disappears at its own distance
    float fade = 1.0f - saturate((length(root.xz - cameraPos.xz) - fadeValues.x) / (fadeValues.y - fadeValues.x));
    fade *= cameraHeightFade.x;
    pos.y *= fade;
    float visible = IN.blade.w >= fade ? 0.0f : 1.0f;

    // turn the blade into the direction of the mow map
    float scale = clamp(mow.z * mow.z, 0.4f, 1.0f);
    float2 dir = normalize(mow.xy * 2.0f - 1.0f);
    pos.xz += float2(IN.blade.x * dir.y - dir.x * IN.blade.y, dot(IN.blade.xy, dir)) * scale;
    pos *= visible;
    pos *= step(0.5f, mow.z);
    float3 normal = float3(IN.normal.x * dir.y - dir.x * IN.normal.z, IN.normal.y, dot(IN.normal.xz, dir));
    OUT.rootNormal.zw = normal.xy / normal.z;

    OUT.position = mul(float4(pos, 1.0f), ViewProjection);
    OUT.rootNormal.xy = root.xz;
    OUT.worldPos = float4(pos, IN.blade.z);
    return OUT;
}

float3 tint_light(float3 light)
{
    float bright = saturate(dot(light, float3(0.299f, 0.587f, 0.114f)) + SunColor.w - 0.5f);
    float3 tint = lerp(ShadowColor.xyz, SunColor.xyz, bright);
    return max(lerp(light, light * tint, ShadowColor.w), 0.0f);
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
        pos = pos + offset;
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

float4 ps_basic(PS_INPUT IN) : SV_TARGET
{
    float3 normal = normalize(float3(IN.rootNormal.zw, 1.0f));

    // point on the ground that has the same shadow
    float3 pos = -IN.worldPos.y / sun_direction.y * sun_direction.xyz + IN.worldPos.xyz;
    float2 shadow = saturate(flat_shadow(pos));
    float2 uv = (IN.rootNormal.xy - StadiumUVDimensions.xy) / (StadiumUVDimensions.zw - StadiumUVDimensions.xy);
    float2 uvMow = float2(uv.y, 1.0f - uv.x);
    float dist = saturate((length(cameraPos.xyz - pos) - lightingFadeValues.x) / (lightingFadeValues.y - lightingFadeValues.x));
    float3 view = normalize(EyePt.zxy - float3(IN.rootNormal.yx, 0.0f));

    // light maps: slice 0 = light from all sides, slice 1 = baked light, w = how much light of the sun arrives
    float4 key = tlightmap.Sample(Sampler_LinearClamp, float3(IN.rootNormal.yx / 14000.0f + 0.5f, 1.0f));
    key *= key;
    key.xyz *= 2.0f;
    float3 indirect;
    [branch] if (useRadiosity)
        indirect = irradianceTexture.Sample(Sampler_AnisoWrap, (IN.rootNormal.yx + 7000.0f) / 14000.0f).xyz * LightMapBlendParams.y;
    else
    {
        float4 ambientMap = tlightmap.Sample(Sampler_LinearClamp, float3(IN.rootNormal.yx / 14000.0f + 0.5f, 0.0f));
        ambientMap.xyz *= 1.0f / max(ambientMap.w, 0.0001f);
        ambientMap.xyz *= ambientMap.xyz;
        indirect = ambientMap.xyz * LightMapBlendParams.w;
    }
    float NdotL = max(normalize(-sun_direction.xyz).y, 0.0f);
    float3 direct = NdotL * key.w * sun_direction.w * sun_color.xyz * sun_color.w + key.xyz;

    float4 mow = tmow.Sample(Sampler_LinearWrap, uvMow);     // xy = direction, z = 1 - snow, w = condition of the grass (0 = dirt)

    // blend the two grass colours by mow map and view direction
    float3 n = float3(mow.yx * 2.0f - 1.0f, 0.5f);
    float bump = dot(n, view + float3(0.0f, 0.4f, 0.0f)) * pitch_bumpiness.x;
    float specular = lerp(SpecParams.z, SpecParams.w, IN.worldPos.w) * (1.0f - dist);
    float ao = lerp(lerp(AoParams.y, AoParams.z, IN.worldPos.w), 1.0f, dist);
    [flatten] if (!IN.isFrontFace)
    {
        normal = -normal;
        specular = 0.0f;
    }
    float3 color = lerp(GrassColor2.xyz * GrassColor2.xyz, GrassColor.xyz * GrassColor.xyz, bump);
    [flatten] if (!IN.isFrontFace)
        color = lerp(GroundSideColor.xyz * GroundSideColor.xyz, color, dist);
    float2 detail = tbase.Sample(Sampler_LinearWrap, uv * 20.0f).xy;
    color *= detail.x;

    [branch] if (pitchSprayEnabled > 0)
    {
        float amount = spray_amount(pos.xz);
        float4 spray = float4(sprayConstants[0].color, amount * sprayConstants[0].intensity);
        spray *= spray;
        color = lerp(color, spray.xyz, spray.w);
    }

    // highlight of a fixed light
    float3 refl = normalize(reflect(normalize(pos - EyePt.xyz), normal));
    float highlight = pow(saturate(dot(normalize(float3(2.5f, 4.0f, -1.0f)), refl)), SpecParams.y) * SpecParams.x;
    color += specular * (highlight * key.w * shadow.x) * sun_direction.w * sun_color.xyz * sun_color.w;

    // pitch lines and dirt
    color += tpitchlines.Sample(tpitchlinesSampler, uv.yx * 2.0f).x * (PitchLineColor.xyz * PitchLineColor.xyz) * PitchLineColor.w;
    float3 dirt = pitch_dirtColor.xyz * pitch_dirtColor.xyz;
    color = lerp(detail.y * dirt, color, mow.w);

    // snow, or puddles where the pitch is wet
    float snowAmount = 1.0f - mow.z;
    float wet = min((WetAmount - wetnessMap.Sample(Sampler_LinearWrap, uvMow).x) * mow.w * PitchIsSnow, 1.0f);
    snowAmount = saturate(wet * 0.25f + snowAmount);
    color = lerp(color, detail.y * (pitch_snowColor.xyz * pitch_snowColor.xyz), snowAmount);

    float3 light = indirect * shadow.y + direct * shadow.x;
    light = hasRadiosity ? light : tint_light(light);
    float4 result;
    result.xyz = saturate(color * light * ao * GrassExposure.x);
    result.w = 0.0f;
    return result;
}

float4 ps_basic_alpha(PS_INPUT IN) : SV_TARGET
{
    float3 normal = normalize(float3(IN.rootNormal.zw, 1.0f));

    // point on the ground that has the same shadow
    float3 pos = -IN.worldPos.y / sun_direction.y * sun_direction.xyz + IN.worldPos.xyz;
    float2 shadow = saturate(flat_shadow(pos));
    float2 uv = (IN.rootNormal.xy - StadiumUVDimensions.xy) / (StadiumUVDimensions.zw - StadiumUVDimensions.xy);
    float2 uvMow = float2(uv.y, 1.0f - uv.x);
    float dist = saturate((length(cameraPos.xyz - pos) - lightingFadeValues.x) / (lightingFadeValues.y - lightingFadeValues.x));
    float3 view = normalize(EyePt.zxy - float3(IN.rootNormal.yx, 0.0f));

    // light maps: slice 0 = light from all sides, slice 1 = baked light, w = how much light of the sun arrives
    float4 key = tlightmap.Sample(Sampler_LinearClamp, float3(IN.rootNormal.yx / 14000.0f + 0.5f, 1.0f));
    key *= key;
    key.xyz *= 2.0f;
    float3 indirect;
    [branch] if (useRadiosity)
        indirect = irradianceTexture.Sample(Sampler_AnisoWrap, (IN.rootNormal.yx + 7000.0f) / 14000.0f).xyz * LightMapBlendParams.y;
    else
    {
        float4 ambientMap = tlightmap.Sample(Sampler_LinearClamp, float3(IN.rootNormal.yx / 14000.0f + 0.5f, 0.0f));
        ambientMap.xyz *= 1.0f / max(ambientMap.w, 0.0001f);
        ambientMap.xyz *= ambientMap.xyz;
        indirect = ambientMap.xyz * LightMapBlendParams.w;
    }
    float NdotL = max(normalize(-sun_direction.xyz).y, 0.0f);
    float3 direct = NdotL * key.w * sun_direction.w * sun_color.xyz * sun_color.w + key.xyz;

    float4 mow = tmow.Sample(Sampler_LinearWrap, uvMow);     // xy = direction, z = 1 - snow, w = condition of the grass (0 = dirt)

    // blend the two grass colours by mow map and view direction
    float3 n = float3(mow.yx * 2.0f - 1.0f, 0.5f);
    float bump = dot(n, view + float3(0.0f, 0.4f, 0.0f)) * pitch_bumpiness.x;
    float specular = lerp(SpecParams.z, SpecParams.w, IN.worldPos.w) * (1.0f - dist);
    float ao = lerp(lerp(AoParams.y, AoParams.z, IN.worldPos.w), 1.0f, dist);
    [flatten] if (!IN.isFrontFace)
    {
        normal = -normal;
        specular = 0.0f;
    }
    float3 color = lerp(GrassColor2.xyz * GrassColor2.xyz, GrassColor.xyz * GrassColor.xyz, bump);
    [flatten] if (!IN.isFrontFace)
        color = lerp(GroundSideColor.xyz * GroundSideColor.xyz, color, dist);
    float2 detail = tbase.Sample(Sampler_LinearWrap, uv * 20.0f).xy;
    color *= detail.x;

    [branch] if (pitchSprayEnabled > 0)
    {
        float amount = spray_amount(pos.xz);
        float4 spray = float4(sprayConstants[0].color, amount * sprayConstants[0].intensity);
        spray *= spray;
        color = lerp(color, spray.xyz, spray.w);
    }

    // highlight of a fixed light
    float3 refl = normalize(reflect(normalize(pos - EyePt.xyz), normal));
    float highlight = pow(saturate(dot(normalize(float3(2.5f, 4.0f, -1.0f)), refl)), SpecParams.y) * SpecParams.x;
    color += specular * (highlight * key.w * shadow.x) * sun_direction.w * sun_color.xyz * sun_color.w;

    // pitch lines and dirt
    color += tpitchlines.Sample(tpitchlinesSampler, uv.yx * 2.0f).x * (PitchLineColor.xyz * PitchLineColor.xyz) * PitchLineColor.w;
    float3 dirt = pitch_dirtColor.xyz * pitch_dirtColor.xyz;
    color = lerp(detail.y * dirt, color, mow.w);

    // snow, or puddles where the pitch is wet
    float snowAmount = 1.0f - mow.z;
    float wet = min((WetAmount - wetnessMap.Sample(Sampler_LinearWrap, uvMow).x) * mow.w * PitchIsSnow, 1.0f);
    snowAmount = saturate(wet * 0.25f + snowAmount);
    color = lerp(color, detail.y * (pitch_snowColor.xyz * pitch_snowColor.xyz), snowAmount);

    float3 light = indirect * shadow.y + direct * shadow.x;
    light = hasRadiosity ? light : tint_light(light);
    float4 result;
    result.xyz = saturate(color * light * ao * GrassExposure.x);

    // fade out with the distance
    float fade = 1.0f - saturate((length(IN.rootNormal.xy - cameraPos.xz) - fadeValues.z) / (fadeValues.w - fadeValues.z));
    result.w = fade * cameraHeightFade.x;
    return result;
}

float4 ps_pbr(PS_INPUT IN) : SV_TARGET
{
    float3 normal = normalize(float3(IN.rootNormal.zw, 1.0f));

    // point on the ground that has the same shadow
    float3 pos = -IN.worldPos.y / sun_direction.y * sun_direction.xyz + IN.worldPos.xyz;
    float shadow = flat_shadow(pos).x;
    float2 uv = (IN.rootNormal.xy - StadiumUVDimensions.xy) / (StadiumUVDimensions.zw - StadiumUVDimensions.xy);
    float2 uvMow = float2(uv.y, 1.0f - uv.x);
    float dist = saturate((length(cameraPos.xz - IN.rootNormal.xy) - lightingFadeValues.x) / (lightingFadeValues.y - lightingFadeValues.x));
    float3 view = normalize(EyePt.zxy - float3(IN.rootNormal.yx, 0.0f));

    // light maps: slice 0 = light from all sides, slice 1 = baked light
    float2 uvIrradiance = (IN.rootNormal.yx + 7000.0f) / 14000.0f;
    float4 ambientMap = tlightmap.Sample(Sampler_LinearClamp, float3(IN.rootNormal.yx / 14000.0f + 0.5f, 0.0f));
    ambientMap.xyz *= 1.0f / max(ambientMap.w, 0.0001f);
    ambientMap.xyz *= ambientMap.xyz;
    float3 key = tlightmap.Sample(Sampler_LinearClamp, float3(IN.rootNormal.yx / 14000.0f + 0.5f, 1.0f)).xyz;
    key *= key;
    key = shadow * shadow * key;

    float3 mow = tmow.Sample(Sampler_LinearWrap, uvMow).xyz;     // xy = direction, z = condition of the grass (0 = dirt)

    // blend the two grass colours by mow map and view direction
    float3 n = float3(mow.yx * 2.0f - 1.0f, 0.5f);
    float bump = dot(n, view + float3(0.0f, 0.4f, 0.0f)) * pitch_bumpiness.x;
    float specular = lerp(SpecParams.z, SpecParams.w, IN.worldPos.w) * (1.0f - dist);
    float ao = lerp(lerp(AoParams.y, AoParams.z, IN.worldPos.w), 1.0f, dist);
    [flatten] if (!IN.isFrontFace)
    {
        normal = -normal;
        specular = 0.0f;
    }
    float3 color = lerp(GrassColor2.xyz * GrassColor2.xyz, GrassColor.xyz * GrassColor.xyz, bump);
    [flatten] if (!IN.isFrontFace)
        color = lerp(GroundSideColor.xyz * GroundSideColor.xyz, color, dist);
    float2 detail = tbase.Sample(Sampler_LinearWrap, uv * 20.0f).xy;
    color *= detail.x;

    [branch] if (pitchSprayEnabled > 0)
    {
        float amount = spray_amount(pos.xz);
        float4 spray = float4(sprayConstants[0].color, amount * sprayConstants[0].intensity);
        spray *= spray;
        color = lerp(color, spray.xyz, spray.w);
    }

    // pitch lines and dirt
    color += tpitchlines.Sample(tpitchlinesSampler, uv.yx * 2.0f).y * (PitchLineColor.xyz * PitchLineColor.xyz) * PitchLineColor.w;
    float3 dirt = pitch_dirtColor.xyz * pitch_dirtColor.xyz;
    color = lerp(detail.y * dirt, color, mow.z);

    key *= 2.0f;
    float3 L = normalize(-sun_direction.xyz);
    float NdotL = saturate(L.y);
    float3 refl = normalize(reflect(normalize(pos - EyePt.xyz), normal));
    float highlight = pow(saturate(dot(L, refl)), SpecParams.y);
    highlight = specular * SpecParams.x * highlight;
    float3 direct = NdotL * key;
    float3 spec = highlight * key;
    float3 indirect = irradianceTexture.Sample(Sampler_AnisoWrap, uvIrradiance).xyz * ambientMap.xyz;
    color *= GrassExposure.x;
    float4 result;
    result.xyz = (color * (direct + indirect) + spec) * ao;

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
            spec = (debug & 8) ? spec : 0.0f;
            if (debug & 2) result.xyz *= color;
            result.xyz += spec;
        }
    }
    result.w = 0.0f;
    return result;
}

float4 ps_pbr_alpha(PS_INPUT IN) : SV_TARGET
{
    float3 normal = normalize(float3(IN.rootNormal.zw, 1.0f));

    // point on the ground that has the same shadow
    float3 pos = -IN.worldPos.y / sun_direction.y * sun_direction.xyz + IN.worldPos.xyz;
    float shadow = flat_shadow(pos).x;
    float2 uv = (IN.rootNormal.xy - StadiumUVDimensions.xy) / (StadiumUVDimensions.zw - StadiumUVDimensions.xy);
    float2 uvMow = float2(uv.y, 1.0f - uv.x);
    float dist = saturate((length(cameraPos.xz - IN.rootNormal.xy) - lightingFadeValues.x) / (lightingFadeValues.y - lightingFadeValues.x));
    float3 view = normalize(EyePt.zxy - float3(IN.rootNormal.yx, 0.0f));

    // light maps: slice 0 = light from all sides, slice 1 = baked light
    float2 uvIrradiance = (IN.rootNormal.yx + 7000.0f) / 14000.0f;
    float4 ambientMap = tlightmap.Sample(Sampler_LinearClamp, float3(IN.rootNormal.yx / 14000.0f + 0.5f, 0.0f));
    ambientMap.xyz *= 1.0f / max(ambientMap.w, 0.0001f);
    ambientMap.xyz *= ambientMap.xyz;
    float3 key = tlightmap.Sample(Sampler_LinearClamp, float3(IN.rootNormal.yx / 14000.0f + 0.5f, 1.0f)).xyz;
    key *= key;
    key = shadow * shadow * key;

    float3 mow = tmow.Sample(Sampler_LinearWrap, uvMow).xyz;     // xy = direction, z = condition of the grass (0 = dirt)

    // blend the two grass colours by mow map and view direction
    float3 n = float3(mow.yx * 2.0f - 1.0f, 0.5f);
    float bump = dot(n, view + float3(0.0f, 0.4f, 0.0f)) * pitch_bumpiness.x;
    float specular = lerp(SpecParams.z, SpecParams.w, IN.worldPos.w) * (1.0f - dist);
    float ao = lerp(lerp(AoParams.y, AoParams.z, IN.worldPos.w), 1.0f, dist);
    [flatten] if (!IN.isFrontFace)
    {
        normal = -normal;
        specular = 0.0f;
    }
    float3 color = lerp(GrassColor2.xyz * GrassColor2.xyz, GrassColor.xyz * GrassColor.xyz, bump);
    [flatten] if (!IN.isFrontFace)
        color = lerp(GroundSideColor.xyz * GroundSideColor.xyz, color, dist);
    float2 detail = tbase.Sample(Sampler_LinearWrap, uv * 20.0f).xy;
    color *= detail.x;

    [branch] if (pitchSprayEnabled > 0)
    {
        float amount = spray_amount(pos.xz);
        float4 spray = float4(sprayConstants[0].color, amount * sprayConstants[0].intensity);
        spray *= spray;
        color = lerp(color, spray.xyz, spray.w);
    }

    // pitch lines and dirt
    color += tpitchlines.Sample(tpitchlinesSampler, uv.yx * 2.0f).y * (PitchLineColor.xyz * PitchLineColor.xyz) * PitchLineColor.w;
    float3 dirt = pitch_dirtColor.xyz * pitch_dirtColor.xyz;
    color = lerp(detail.y * dirt, color, mow.z);

    key *= 2.0f;
    float3 L = normalize(-sun_direction.xyz);
    float NdotL = saturate(L.y);
    float3 refl = normalize(reflect(normalize(pos - EyePt.xyz), normal));
    float highlight = pow(saturate(dot(L, refl)), SpecParams.y);
    highlight = specular * SpecParams.x * highlight;
    float3 direct = NdotL * key;
    float3 spec = highlight * key;
    float3 indirect = irradianceTexture.Sample(Sampler_AnisoWrap, uvIrradiance).xyz * ambientMap.xyz;
    color *= GrassExposure.x;
    float4 result;
    result.xyz = (color * (direct + indirect) + spec) * ao;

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
            spec = (debug & 8) ? spec : 0.0f;
            if (debug & 2) result.xyz *= color;
            result.xyz += spec;
        }
    }

    // fade out with the distance
    float fade = 1.0f - saturate((length(IN.rootNormal.xy - cameraPos.xz) - fadeValues.z) / (fadeValues.w - fadeValues.z));
    result.w = fade * cameraHeightFade.x;
    return result;
}

technique basic
{
    pass P0
    {
        ZEnable = true;
        ZWriteEnable = true;
        CullMode = None;
        VertexShader = compile vs_5_0 vs_main();
        PixelShader = compile ps_5_0 ps_basic();
    }
}

technique basicAlpha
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
        PixelShader = compile ps_5_0 ps_basic_alpha();
    }
}

technique basicPBR
{
    pass P0
    {
        ZEnable = true;
        ZWriteEnable = true;
        CullMode = None;
        VertexShader = compile vs_5_0 vs_main();
        PixelShader = compile ps_5_0 ps_pbr();
    }
}

technique basicAlphaPBR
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
        PixelShader = compile ps_5_0 ps_pbr_alpha();
    }
}

cbuffer Vertex
{
    float4x4 Projection : PROJECTION;
    float4 Color : fifarna;
};

VS_OUTPUT2 vs_dynamicmap(VS_INPUT2 IN)
{
    VS_OUTPUT2 OUT;
    OUT.position = mul(float4(IN.position, 1.0f), Projection);
    OUT.uv = float4(OUT.position.xy / OUT.position.w, IN.uv);
    return OUT;
}

float4 ps_dynamicmap(VS_OUTPUT2 IN) : SV_Target
{
    return footTexture.Sample(Sampler_LinearBorder, IN.uv.zw) * Color;
}

technique dynamicmap
{
    pass P0
    {
        AlphaBlendEnable = true;
        SrcBlend = One;
        DestBlend = One;
        BlendOp = Max;
        ZEnable = true;
        ZWriteEnable = false;
        CullMode = None;
        VertexShader = compile vs_5_0 vs_dynamicmap();
        PixelShader = compile ps_5_0 ps_dynamicmap();
    }
}
