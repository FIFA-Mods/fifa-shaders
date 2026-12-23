// crowd3d_chair.fx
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

struct VS_INPUT
{
    float4 position : POSITION0;
    float4 normal : NORMAL0;
    float2 uv : TEXCOORD0;
    // one per spectator
    float4 offset : TEXCOORD1;
    uint4 instance : TEXCOORD2;     // z = index of the colour, w = index of the rotation
    float4 light : TEXCOORD3;       // xyz = light from all sides, w = light of the sun
};

struct VS_OUTPUT
{
    float4 worldPos : POSITION0;    // w = normal.x
    float4 uv : TEXCOORD3;          // zw = normal.yz
    float4 light : COLOR0;
    uint colorIndex : COLOR2;
    float4 position : SV_POSITION;
};

VS_OUTPUT vs_main(VS_INPUT IN)
{
    VS_OUTPUT OUT;
    float2 rotation = layout_rotation_uvs[IN.instance.w].xy;
    float3 position = rotate(IN.position.xyz, rotation) + IN.offset.xyz;
    float3 normal = rotate(IN.normal.xyz, rotation);
    OUT.worldPos = float4(position, normal.x);
    OUT.uv = float4(IN.uv, normal.yz);
    OUT.light = IN.light * IN.light;
    OUT.light.w *= 2.0f;
    OUT.colorIndex = IN.instance.z;
    OUT.position = mul(float4(position, 1.0f), ViewProjection);
    return OUT;
}

struct VS_INPUT_NEAR
{
    float4 position : POSITION0;
    float4 normal : NORMAL0;
    float2 uv : TEXCOORD0;
    // one per spectator
    float4 offset : TEXCOORD1;
    uint4 instance : TEXCOORD2;     // z = index of the colour, w = index of the rotation
    float4 light : TEXCOORD3;       // xyz = light from all sides, w = light of the sun
};

struct VS_OUTPUT_NEAR
{
    float4 worldPos : POSITION0;    // w = normal.x
    float4 uv : TEXCOORD3;          // zw = normal.yz
    float4 light : COLOR0;
    uint colorIndex : COLOR2;
    float4 position : SV_POSITION;
};

VS_OUTPUT_NEAR vs_main_near(VS_INPUT_NEAR IN)
{
    VS_OUTPUT_NEAR OUT;
    float2 rotation = layout_rotation_uvs[IN.instance.w].xy;
    float3 position = rotate(IN.position.xyz, rotation) + IN.offset.xyz;
    float3 normal = rotate(IN.normal.xyz, rotation);
    OUT.worldPos = float4(position, normal.x);
    OUT.uv = float4(IN.uv, normal.yz);
    OUT.light = IN.light * IN.light;
    OUT.light.w *= 2.0f;
    OUT.colorIndex = IN.instance.z;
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

    // the texture alpha selects the parts with the colour of the spectator
    float3 layoutColor = layout_colors[IN.colorIndex].xyz;
    layoutColor *= layoutColor;
    float4 color = diffuseTexture.Sample(Sampler_LinearWrap, IN.uv.xy);
    color.xyz *= color.xyz;
    float3 albedo = lerp(color.xyz, layoutColor * (color.xyz * color.w), saturate(color.w * 4.0f));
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

    // the texture alpha selects the parts with the colour of the spectator
    float4 color = diffuseTexture.Sample(Sampler_LinearWrap, IN.uv.xy);
    float3 albedo = color.xyz * color.xyz * lerp(1.0f, layout_colors[IN.colorIndex].xyz, color.w);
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

    // the texture alpha selects the parts with the colour of the spectator
    float3 layoutColor = layout_colors[IN.colorIndex].xyz;
    layoutColor *= layoutColor;
    float4 color = diffuseTexture.Sample(Sampler_LinearWrap, IN.uv.xy);
    color.xyz *= color.xyz;
    float3 albedo = lerp(color.xyz, layoutColor * (color.xyz * color.w), saturate(color.w * 4.0f));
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

    // the texture alpha selects the parts with the colour of the spectator
    float4 color = diffuseTexture.Sample(Sampler_LinearWrap, IN.uv.xy);
    float3 albedo = color.xyz * color.xyz * lerp(1.0f, layout_colors[IN.colorIndex].xyz, color.w);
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
