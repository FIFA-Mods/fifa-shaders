// crowd3d_jersey.fx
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
Texture2D occlusionMap_dry;
Texture2D occlusionMap_wet;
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

cbuffer JitterInfo
{
    float4 JitterHeightScaleOffset;
};

float4 eyePosition = { 0.0f, 0.0f, 0.0f, 0.0f };
float2 fresnelCore_KeyEnv = { 0.3f, 0.1f };
float2 ambientMinDifSpec = { 0.25f, 0.5f };
float ambientMin = 0.15f;
float WetAmount = 0.0f;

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

// around the vertical axis
float3 rotate(float3 v, float2 rotation)
{
    return float3(dot(v.zx, rotation), v.y, dot(float2(v.z, -v.x), rotation.yx));
}

// SkinningTexture has one line per pose and three texels per bone
float3x4 bone_rows(uint bone, uint pose)
{
    float3x4 m;
    m[0] = SkinningTexture.Load(int3(bone * 3, pose, 0));
    m[1] = SkinningTexture.Load(int3(bone * 3 + 1, pose, 0));
    m[2] = SkinningTexture.Load(int3(bone * 3 + 2, pose, 0));
    return m;
}

// x = scale, y = offset of the height, different for every spectator
float2 height_jitter(uint amount)
{
    return lerp(JitterHeightScaleOffset.xw, JitterHeightScaleOffset.yz, amount / 255.0f);
}

struct VS_INPUT
{
    float4 position : POSITION0;
    float4 normal : NORMAL0;
    float2 uv : TEXCOORD0;
    uint4 blendIndices : BLENDINDICES0;
    float4 blendWeight : BLENDWEIGHT0;
    // one per spectator
    float4 offset : TEXCOORD1;      // w = line in SkinningTexture
    uint4 instance : TEXCOORD2;     // y = height variation (0 to 255), w = index of the rotation
    float4 light : TEXCOORD3;       // xyz = light from all sides, w = light of the sun
};

struct VS_OUTPUT
{
    float4 worldPos : POSITION0;    // w = normal.x
    float4 uv : TEXCOORD3;          // zw = normal.yz
    float4 light : COLOR0;
    float4 position : SV_POSITION;
};

VS_OUTPUT vs_main(VS_INPUT IN)
{
    VS_OUTPUT OUT;
    float2 rotation = layout_rotation_uvs[IN.instance.w].xy;
    float3x4 rows = bone_rows(IN.blendIndices.x, (uint)floor(IN.offset.w));
    float4x3 m = transpose(rows);
    float2 jitter = height_jitter(IN.instance.y);
    float3 position = rotate(mul(float4(IN.position.xyz, 1.0f), m), rotation);
    position *= jitter.x;
    position.y += jitter.y;
    position += IN.offset.xyz;
    float3 normal = rotate(mul(IN.normal.xyz, (float3x3)m), rotation);
    OUT.worldPos = float4(position, normal.x);
    OUT.uv = float4(IN.uv, normal.yz);
    OUT.light = IN.light * IN.light;
    OUT.light.w *= 2.0f;
    OUT.position = mul(float4(position, 1.0f), ViewProjection);
    return OUT;
}

struct VS_INPUT_NEAR
{
    float4 position : POSITION0;
    float4 normal : NORMAL0;
    float4 tangent : TANGENT0;
    float2 uv : TEXCOORD0;
    uint4 blendIndices : BLENDINDICES0;
    float4 blendWeight : BLENDWEIGHT0;
    // one per spectator
    float4 offset : TEXCOORD1;      // w = line in SkinningTexture
    uint4 instance : TEXCOORD2;     // y = height variation (0 to 255), w = index of the rotation
    float4 light : TEXCOORD3;       // xyz = light from all sides, w = light of the sun
};

struct VS_OUTPUT_NEAR
{
    float4 worldPos : POSITION0;    // w = normal.x
    float4 uv : TEXCOORD3;          // zw = normal.yz
    float4 tangent : TANGENT0;
    float4 light : COLOR0;
    float4 position : SV_POSITION;
};

VS_OUTPUT_NEAR vs_main_near(VS_INPUT_NEAR IN)
{
    VS_OUTPUT_NEAR OUT;
    float2 rotation = layout_rotation_uvs[IN.instance.w].xy;
    float3x4 rows = bone_rows(IN.blendIndices.x, (uint)floor(IN.offset.w));
    float4x3 m = transpose(rows);
    float2 jitter = height_jitter(IN.instance.y);
    float3 position = rotate(mul(float4(IN.position.xyz, 1.0f), m), rotation);
    position *= jitter.x;
    position.y += jitter.y;
    position += IN.offset.xyz;
    float3 normal = rotate(mul(IN.normal.xyz, (float3x3)m), rotation);
    OUT.worldPos = float4(position, normal.x);
    OUT.uv = float4(IN.uv, normal.yz);
    OUT.tangent.xyz = rotate(mul(IN.tangent.xyz, (float3x3)m), rotation);
    OUT.light = IN.light * IN.light;
    OUT.light.w *= 2.0f;
    OUT.position = mul(float4(position, 1.0f), ViewProjection);
    return OUT;
}

float luminance(float3 c) { return dot(c, float3(0.299f, 0.587f, 0.114f)); }

// lighting in the style of FIFA 14
float4 ps_main(VS_OUTPUT IN) : SV_Target
{
    float3 v = normalize(eyePosition.xyz - IN.worldPos.xyz);
    float3 n = normalize(float3(IN.worldPos.w, IN.uv.zw));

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

    float2 envScale = envLgt_param_0.wx * mtl_param_2.z;
    envSpecular *= envScale.y;
    // less light on the sides that look away from the middle of the pitch
    float facing = saturate(dot(normalize(-IN.worldPos.xyz), n));
    float3 ambient = max(facing, ambientMin) * IN.light.xyz;
    envSpecular *= ambient;

    float3 l = normalize(-keyLgt_param_0.xyz);
    float3 h = normalize(l + v);
    float NdotL = saturate(dot(n, l)) * IN.light.w * mtl_param_2.z;
    float NdotH = saturate(dot(h, n));
    envTexture = envDiffuseTexture.SampleLevel(Sampler_LinearClamp, n, 5.0f);
    float3 envDiffuse = envTexture.xyz / envTexture.w;
    envDiffuse = lerp(envDiffuse, luminance(envDiffuse), envLgt_param_1.x) * envScale.x;
    float highlight = min(pow(NdotH, mtl_param_2.x), 1.0f) * IN.light.w;
    float3 keySpecular = keyLgt_param_2.xyz * keyLgt_param_2.w * highlight;
    float spec = mtl_param_2.y * 0.05f;
    float3 keyDiffuse = keyLgt_param_1.xyz * keyLgt_param_1.xyz * keyLgt_param_1.w * NdotL;

    float3 color = diffuseTexture.Sample(Sampler_LinearWrap, IN.uv.xy).xyz;
    float3 albedo = color * color;
    float3 result = (keyDiffuse + (envDiffuse * ambient + envLgt_param_1.y)) * albedo + (keySpecular + envSpecular) * spec;

    // debug views, the bits select what is visible
    if (debug & 1)
    {
        float3 diffusePart = 0.0f;
        float3 specularPart = 0.0f;
        if (debug & 4) diffusePart += keyDiffuse;
        if (debug & 16) diffusePart += envDiffuse * ambient;
        if (debug & 8) specularPart += spec * keySpecular;
        if (debug & 32) specularPart += spec * envSpecular;
        if (debug & 2) diffusePart *= albedo;
        result = diffusePart + specularPart;
        if (debug == 3)
            result = albedo;
    }
    return float4(result, 1.0f);
}

// simple version of the new lighting: no reflections
float4 ps_pbr(VS_OUTPUT IN) : SV_TARGET
{
    // less light on the sides that look away from a point 3000 units above the centre
    float3 up = normalize(float3(0.0f, 3000.0f, 0.0f) - IN.worldPos.xyz);
    float3 n = normalize(float3(IN.worldPos.w, IN.uv.zw));
    float3 ambient = IN.light.xyz * (dot(n, up) * 0.5f + 0.5f);

    float3 l = normalize(-sun_direction.xyz);
    float3 sun = sun_color.xyz * sun_direction.w * sun_color.w;
    float3 diffuseLight = saturate(dot(l, n)) * sun * IN.light.w;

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

// lighting in the style of FIFA 14
float4 ps_main_near(VS_OUTPUT_NEAR IN) : SV_Target
{
    float3 normal = normalize(float3(IN.worldPos.w, IN.uv.zw));
    float3 binormal = normalize(cross(normal, IN.tangent.xyz));
    float3 bump;
    bump.xy = wrinkleMap.Sample(Sampler_LinearClamp, float3(IN.uv.xy, 3.0f)).xy * 2.0f - 1.0f;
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

    float ao = lerp(occlusionMap_dry.Sample(Sampler_LinearWrap, IN.uv.xy).x,
                    occlusionMap_wet.Sample(Sampler_LinearWrap, IN.uv.xy).x, saturate(WetAmount));
    ao = pow(ao, mtl_param_2.z);
    float2 envScale = ao * envLgt_param_0.wx;
    envSpecular *= envScale.y;
    // less light on the sides that look away from the middle of the pitch
    float facing = saturate(dot(normalize(-IN.worldPos.xyz), n));
    float3 ambient = max(facing, ambientMin) * IN.light.xyz;
    envSpecular *= ambient;

    float3 l = normalize(-keyLgt_param_0.xyz);
    float3 h = normalize(l + v);
    float NdotL = ao * (saturate(dot(n, l)) * IN.light.w);
    float NdotH = saturate(dot(h, n));
    envTexture = envDiffuseTexture.SampleLevel(Sampler_LinearClamp, n, 5.0f);
    float3 envDiffuse = envTexture.xyz / envTexture.w;
    envDiffuse = lerp(envDiffuse, luminance(envDiffuse), envLgt_param_1.x) * envScale.x;
    float highlight = min(pow(NdotH, mtl_param_2.x), 1.0f) * IN.light.w;
    float3 keySpecular = keyLgt_param_2.xyz * keyLgt_param_2.w * highlight;
    float spec = coeffMap.Sample(Sampler_LinearWrap, IN.uv.xy).y * mtl_param_2.y;
    float3 keyDiffuse = keyLgt_param_1.xyz * keyLgt_param_1.xyz * keyLgt_param_1.w * NdotL;

    float3 color = diffuseTexture.Sample(Sampler_LinearWrap, IN.uv.xy).xyz;
    float3 albedo = color * color;
    float3 result = (keyDiffuse + (envDiffuse * ambient + envLgt_param_1.y)) * albedo + (keySpecular + envSpecular) * spec;

    // debug views, the bits select what is visible
    if (debug & 1)
    {
        float3 diffusePart = 0.0f;
        float3 specularPart = 0.0f;
        if (debug & 4) diffusePart += keyDiffuse;
        if (debug & 16) diffusePart += envDiffuse * ambient;
        if (debug & 8) specularPart += spec * keySpecular;
        if (debug & 32) specularPart += spec * envSpecular;
        if (debug & 2) diffusePart *= albedo;
        result = diffusePart + specularPart;
        if (debug == 3)
            result = albedo;
    }
    return float4(result, 1.0f);
}

// simple version of the new lighting: no reflections
float4 ps_pbr_near(VS_OUTPUT_NEAR IN) : SV_TARGET
{
    // less light on the sides that look away from a point 3000 units above the centre
    float3 up = normalize(float3(0.0f, 3000.0f, 0.0f) - IN.worldPos.xyz);
    float3 n = normalize(float3(IN.worldPos.w, IN.uv.zw));
    float3 ambient = IN.light.xyz * (dot(n, up) * 0.5f + 0.5f);

    float3 l = normalize(-sun_direction.xyz);
    float3 sun = sun_color.xyz * sun_direction.w * sun_color.w;
    float3 diffuseLight = saturate(dot(l, n)) * sun * IN.light.w;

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

technique lod1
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

technique pbr_lod1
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

technique lod0
{
    pass P0
    {
        AlphaBlendEnable = false;
        ColorWriteEnable = 7;
        ZEnable = true;
        ZWriteEnable = true;
        CullMode = CW;
        VertexShader = compile vs_5_0 vs_main_near();
        PixelShader = compile ps_5_0 ps_main_near();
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
        VertexShader = compile vs_5_0 vs_main_near();
        PixelShader = compile ps_5_0 ps_pbr_near();
    }
}
