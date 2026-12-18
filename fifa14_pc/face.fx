// face.fx
// build: fxc /T fx_2_0 /Op /Gec (9.29.952.3111) - output is byte-identical to the FIFA 14 .fxo

#define DEFAULT_SAMPLER_STATES BorderColor = 0; MipMapLodBias = 0; MaxMipLevel = 0; MaxAnisotropy = 1;

float4 coveragemap_param_0 : global = { 0.0f, 1.0f, 0.0f, 0.0f };
float4 coveragemap_param_1 : global = { 1.0f, 1.0f, 0.0f, 0.0f };
float4 envLgt_param_0 : global = { 50.0f, 0.0065f, 0.0001f, 1.136f };
float4 envLgt_param_1 : global = { 0.0f, 0.036f, -3.0f, 155.8f };
float4 keyLgt_param_0 : global = { -1.0f, 1.0f, 0.0f, 0.0f };
float4 keyLgt_param_1 : global = { 1.0f, 1.0f, 1.0f, 1.156f };
float4 keyLgt_param_2 : global = { 1.0f, 1.0f, 1.0f, 1.0f };
float4 keyLgt_param_3 : global = { 0.039f, 1.212f, 0.0f, 39.61f };
float4 mtl_param_0 : global = { 0.82f, 0.38294f, 0.38294f, 0.0f };
float4 mtl_param_1 : global = { 1.247f, 0.4416f, 0.0f, 0.0f };
float4 mtl_param_2 : global = { 46.36f, 0.2727f, 1.0f, 1.0f };
float4 shadow_param_0 : global = { 1.0f, 0.017f, 0.0f, 0.0f };
float4 EyePt : EyePt;
float enableSelfShadowing : global = 0.0f;

texture diffuseTexture : textures < string scope = "material"; >;
sampler2D diffuseTextureSampler : textures < string Texture = "diffuseTexture"; > = sampler_state
{
    DEFAULT_SAMPLER_STATES
    Texture = <diffuseTexture>;
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = Linear;
    AddressU = Wrap;
    AddressV = Wrap;
};

texture normalMap : textures < string scope = "material"; >;
sampler2D normalMapSampler : textures < string Texture = "normalMap"; > = sampler_state
{
    DEFAULT_SAMPLER_STATES
    Texture = <normalMap>;
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = Linear;
    AddressU = Wrap;
    AddressV = Wrap;
};

// y = specular mask, z = ambient occlusion, w = amount of the constant tint (mtl_param_0)
texture coeffMap : textures < string scope = "material"; >;
sampler2D coeffMapSampler : textures < string Texture = "coeffMap"; > = sampler_state
{
    DEFAULT_SAMPLER_STATES
    Texture = <coeffMap>;
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = Linear;
    AddressU = Wrap;
    AddressV = Wrap;
};

texture envDiffuseTexture : textures < string scope = "material"; string paramblock = "envDiffuseTexture"; >;
samplerCUBE envDiffuseTextureSampler : textures < string Texture = "envDiffuseTexture"; > = sampler_state
{
    DEFAULT_SAMPLER_STATES
    Texture = <envDiffuseTexture>;
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = Linear;
    AddressU = Clamp;
    AddressV = Clamp;
    AddressW = Clamp;
};

texture envSpecTexture : textures < string scope = "material"; string paramblock = "envSpecTexture"; >;
samplerCUBE envSpecTextureSampler : textures < string Texture = "envSpecTexture"; > = sampler_state
{
    DEFAULT_SAMPLER_STATES
    Texture = <envSpecTexture>;
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = Linear;
    AddressU = Clamp;
    AddressV = Clamp;
    AddressW = Clamp;
};

texture coverageMap : textures < string scope = "material"; >;
sampler2D coverageMapSampler : textures < string Texture = "coverageMap"; > = sampler_state
{
    DEFAULT_SAMPLER_STATES
    Texture = <coverageMap>;
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = None;
    AddressU = Clamp;
    AddressV = Clamp;
};

// strength of the expression wrinkles, one value per face region (see wrinkle_weight)
float4 head_wrinkle_blend0 : global = { 0.2f, 0.2f, 0.2f, 0.2f };
float4 head_wrinkle_blend1 : global = { 0.2f, 0.2f, 0.2f, 0.2f };
float4 head_wrinkle_blend2 : global = { 0.2f, 0.2f, 0.2f, 0.2f };

texture wrinkleMap : textures < string scope = "material"; >;
sampler2D wrinkleMapSampler : textures < string Texture = "wrinkleMap"; > = sampler_state
{
    DEFAULT_SAMPLER_STATES
    Texture = <wrinkleMap>;
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = Linear;
    AddressU = Wrap;
    AddressV = Wrap;
};

texture wrinkleMask : textures < string scope = "material"; >;
sampler2D wrinkleMaskSampler : textures < string Texture = "wrinkleMask"; > = sampler_state
{
    DEFAULT_SAMPLER_STATES
    Texture = <wrinkleMask>;
    MinFilter = Point;
    MagFilter = Point;
    MipFilter = Point;
    AddressU = Wrap;
    AddressV = Wrap;
};

float wrinkle_amplifier : global = 1.0f;

texture shadowMap : textures < string scope = "material"; >;
sampler2D shadowMapSampler : textures < string Texture = "shadowMap"; > = sampler_state
{
    DEFAULT_SAMPLER_STATES
    Texture = <shadowMap>;
    MinFilter = Point;
    MagFilter = Point;
    MipFilter = None;
    AddressU = Clamp;
    AddressV = Clamp;
};

int selfShadowEnable : global = 1;
float4 offsetsize : global = { 0.0f, 0.0f, 1.0f, 1.0f };
float4 PixelOutputConstants : global;

float4x4 ViewInverse : ViewInverse;
float4x4 World : World;
float4x4 WorldViewProjection : WorldViewProjection;
float4x4 LightViewProj1 : LightViewProj1;

// 64 bones, 3 rows each
shared float4 Joint[192] : Skinning < bool unmanaged = 1; string aliasSemantic = "Skinning"; >;

// ---------------------------------------------------------------- vertex shaders

struct VS_INPUT
{
    float4 position : POSITION;
    float4 normal   : NORMAL;
    float4 tangent  : TANGENT;
    float4 uv       : TEXCOORD0;
};

struct VS_INPUT_SKINNED
{
    float4 position     : POSITION;
    float4 normal       : NORMAL;
    float4 tangent      : TANGENT;
    float4 uv           : TEXCOORD0;
    float4 blendWeight  : BLENDWEIGHT;
    float4 blendIndices : BLENDINDICES;
};

struct VS_OUTPUT
{
    float4 position  : POSITION;
    float3 normal    : TEXCOORD0;
    float3 view      : TEXCOORD1;
    float4 worldPos  : TEXCOORD2;
    float2 uv        : TEXCOORD3;
    float3 tangent   : TEXCOORD4;
    float3 binormal  : TEXCOORD5;
    float4 shadowPos : TEXCOORD6;
};

float4x3 skin_matrix(float4 weight, float4 index)
{
    int4 i = index * 3.0f;
    float3x4 m;
    m[0] = Joint[i.x] * weight.x + Joint[i.y] * weight.y + Joint[i.z] * weight.z + Joint[i.w] * weight.w;
    m[1] = Joint[i.x + 1] * weight.x + Joint[i.y + 1] * weight.y + Joint[i.z + 1] * weight.z + Joint[i.w + 1] * weight.w;
    m[2] = Joint[i.x + 2] * weight.x + Joint[i.y + 2] * weight.y + Joint[i.z + 2] * weight.z + Joint[i.w + 2] * weight.w;
    return transpose(m);
}

VS_OUTPUT transform_vertex(float4 pos, float3 normal, float3 tangent, float2 uv)
{
    VS_OUTPUT OUT;
    OUT.position = mul(pos, WorldViewProjection);
    OUT.worldPos = pos;
    OUT.view = normalize(EyePt.xyz - pos.xyz);
    OUT.normal = normal;
    OUT.tangent = tangent;
    OUT.binormal = cross(normal, tangent);
    OUT.uv = uv;
    OUT.shadowPos = mul(float4(pos.xyz, 1.0f), LightViewProj1);
    OUT.shadowPos.xy = OUT.shadowPos.xy * float2(0.5f, -0.5f) + 0.5f;
    OUT.shadowPos.xy = OUT.shadowPos.xy * offsetsize.zw + offsetsize.xy;
    OUT.shadowPos.w = 1.0f;
    return OUT;
}

VS_OUTPUT vs_skinned(VS_INPUT_SKINNED IN)
{
    float4x3 m = skin_matrix(IN.blendWeight, IN.blendIndices);
    float4 pos = float4(mul(float4(IN.position.xyz, 1.0f), m), 1.0f);
    return transform_vertex(pos, mul(IN.normal.xyz, (float3x3)m), mul(IN.tangent.xyz, (float3x3)m), IN.uv.xy);
}

VS_OUTPUT vs_unskinned(VS_INPUT IN)
{
    return transform_vertex(IN.position, IN.normal.xyz, IN.tangent.xyz, IN.uv.xy);
}

// ---------------------------------------------------------------- lighting

#define SHADOWMAP_SIZE 1024.0f

// shadow test for one row of 4 shadow map texels: 1 = in shadow, 0 = lit
float4 shadow_row(float3 pos, float y)
{
    float4 s;
    s.x = tex2D(shadowMapSampler, pos.xy + float2(-1.5f, y) / SHADOWMAP_SIZE).x;
    s.y = tex2D(shadowMapSampler, pos.xy + float2(-0.5f, y) / SHADOWMAP_SIZE).x;
    s.z = tex2D(shadowMapSampler, pos.xy + float2( 0.5f, y) / SHADOWMAP_SIZE).x;
    s.w = tex2D(shadowMapSampler, pos.xy + float2( 1.5f, y) / SHADOWMAP_SIZE).x;
    return ceil(pos.z - s);
}

// 8 bilinear PCF taps in a ring around the pixel (3x3 without the centre), folded into 4x4 point samples
// returns the weighted sum of each row, all 4 rows together range from 0 (lit) to 8 (in shadow)
float4 shadow_pcf(float3 pos)
{
    float2 f = frac(pos.xy * SHADOWMAP_SIZE + 0.5f);
    float2 g = 1.0f - f;
    float4 w = float4(f.y * g.x, g.x * g.y, f.x * g.y, f.x * f.y);
    float4 edge = w.yywz + w.xzxw;
    float4 inner = float4(1.0f, 1.0f, 1.0f, 1.0f) - w.yzxw;
    float4 rows;
    rows.x = dot(shadow_row(pos, -1.5f), float4(w.y, edge.y, edge.y, w.z));
    rows.y = dot(shadow_row(pos, -0.5f), float4(edge.x, inner.x, inner.y, edge.w));
    rows.z = dot(shadow_row(pos,  0.5f), float4(edge.x, inner.z, inner.w, edge.w));
    rows.w = dot(shadow_row(pos,  1.5f), float4(w.x, edge.z, edge.z, w.w));
    return rows;
}

#define PITCH_COVERAGE_SIZE 14000.0f

float luminance(float3 c)
{
    return dot(c, float3(0.299f, 0.587f, 0.114f));
}

// stadium shadow: position projected to the ground along the coverage light direction
float stadium_coverage(float3 worldPos)
{
    float2 pos = (-worldPos.y / coveragemap_param_0.y) * coveragemap_param_0.zx + worldPos.zx;
    return pow(tex2D(coverageMapSampler, pos / PITCH_COVERAGE_SIZE + 0.5f).x, coveragemap_param_1.x);
}

// environment diffuse (RGB / A encoded cube map); light from below fades out between 1x and 2x envLgt_param_1.w height
float3 env_diffuse(float3 N, float height)
{
    float4 envDiff = texCUBE(envDiffuseTextureSampler, N);
    float3 env = envDiff.xyz / envDiff.w + envLgt_param_1.y;
    env = lerp(env, luminance(env), envLgt_param_1.x);
    return env * (1.0f - saturate(-N.y) * saturate((height - envLgt_param_1.w) / envLgt_param_1.w));
}

// tangent space normal map sample to a normalized tangent space normal
float3 unpack_normal(float2 nmap, float scale)
{
    float3 n;
    n.xy = (nmap * 2.0f - 1.0f) * scale;
    n.z = 1.0f;
    return normalize(n);
}

// wrinkleMask stores a region index (0 = none, 1..4) in each channel as index * 55 / 255.
// Every channel picks its own head_wrinkle_blend values: x 4 regions, y 4 regions, z regions 1-2, w regions 3-4.
float4 select_region(float4 t, float4 blend)
{
    return t <= 1.0f ? saturate(t) * blend : 0.0f;
}

float wrinkle_weight(float2 uv)
{
    int4 region = (int4)(tex2D(wrinkleMaskSampler, uv) * 255.0f) / 55;
    float4 first = float4(0.0f, 1.0f, 2.0f, 3.0f);
    float4 w = select_region(region.x - first, float4(head_wrinkle_blend0.z, head_wrinkle_blend2.x, head_wrinkle_blend2.z, head_wrinkle_blend1.x));
    w += select_region(region.y - first, float4(head_wrinkle_blend0.w, head_wrinkle_blend2.y, head_wrinkle_blend2.w, head_wrinkle_blend1.z));
    w += select_region(region.zzww - first, float4(head_wrinkle_blend1.y, head_wrinkle_blend1.w, head_wrinkle_blend0.x, head_wrinkle_blend0.y));
    return dot(1.0f, w);
}

float4 ps_main(VS_OUTPUT IN) : COLOR
{
    float3 n = unpack_normal(tex2D(normalMapSampler, IN.uv).xy, mtl_param_1.y);
    n += wrinkle_weight(IN.uv) * unpack_normal(tex2D(wrinkleMapSampler, IN.uv).xy, wrinkle_amplifier);
    float3 N = normalize(mul(n, float3x3(IN.tangent, IN.binormal, IN.normal)));
    float3 V = IN.view;
    float3 L = normalize(-keyLgt_param_0.xyz);
    float3 H = normalize(L + V);

    float4 coeff = tex2D(coeffMapSampler, IN.uv);
    float shadowScale = shadow_param_0.w * 0.125f;
    float coverage = stadium_coverage(IN.worldPos.xyz);
    float shadow = 1.0f;
    if (selfShadowEnable > 0)
        shadow = saturate(1.0f - dot(shadow_pcf(IN.shadowPos.xyz), shadowScale));

    // x = key light, y = environment
    float2 diff, spec;
    float2 specExp = float2(keyLgt_param_3.w * mtl_param_2.x, envLgt_param_0.z * mtl_param_2.x * 0.05f);

    // key light (keyLgt_param_3: x = diffuse wrap, y = diffuse exponent)
    float NdotL = dot(normalize(L * keyLgt_param_3.x + N), L);
    float NdotH = saturate(dot(H, N));
    float4 key = lit(NdotL, NdotH, specExp.x);
    diff.x = pow(key.y, keyLgt_param_3.y) * shadow * coverage;
    spec.x = key.z * shadow * coverage;

    // environment specular (RGB / A encoded cube map)
    float4 envSpec = texCUBE(envSpecTextureSampler, normalize(reflect(-V, N)));
    envSpec.xyz /= envSpec.w;
    float envPow = pow(luminance(envSpec.xyz), specExp.y);
    float fresnel = lerp(envLgt_param_1.z, 1.0f, 1.0f - abs(dot(N, V)));
    diff.y = 1.0f;
    spec.y = envPow * envLgt_param_0.y * saturate(1.0f - fresnel) + envPow * saturate(fresnel);

    float specMask = coeff.y * mtl_param_2.y;
    float tint = coeff.w * mtl_param_2.w;
    float ao = saturate(diff.x + pow(coeff.z, mtl_param_2.z));

    spec *= diff;
    float3 specColor = keyLgt_param_2.xyz * (spec.x * keyLgt_param_2.w) + envSpec.xyz * (spec.y * envLgt_param_0.x);
    specColor *= specMask;

    diff *= float2(keyLgt_param_1.w, envLgt_param_0.w);
    float3 diffColor = keyLgt_param_1.xyz * diff.x + env_diffuse(N, IN.worldPos.y) * diff.y;

    // the base texture is stored with gamma 2.0
    float3 albedo = tex2D(diffuseTextureSampler, IN.uv).xyz;
    albedo *= albedo;
    albedo += mtl_param_0.xyz * tint;

    float3 color = diffColor * albedo * mtl_param_1.x + specColor;
    return float4(sqrt(color * ao), 0.0f);
}

#define OPAQUE_STATES \
    ColorWriteEnable = 15; \
    CullMode = CW; \
    AlphaTestEnable = false; \
    AlphaBlendEnable = false; \
    ZEnable = true; \
    ZWriteEnable = true; \
    ZFunc = LessEqual;

technique basic
{
    pass P0
    {
        OPAQUE_STATES
        VertexShader = compile vs_3_0 vs_skinned();
        PixelShader = compile ps_3_0 ps_main();
    }
}
technique basic_unskinned
{
    pass P0
    {
        OPAQUE_STATES
        VertexShader = compile vs_3_0 vs_unskinned();
        PixelShader = compile ps_3_0 ps_main();
    }
}

struct VS_INPUT_SILHOUETTE
{
    float4 position     : POSITION;
    float4 blendWeight  : BLENDWEIGHT;
    float4 blendIndices : BLENDINDICES;
};

float4 vs_silhouette_skinned(VS_INPUT_SILHOUETTE IN) : POSITION
{
    float4x3 m = skin_matrix(IN.blendWeight, IN.blendIndices);
    return mul(float4(mul(IN.position, m), 1.0f), WorldViewProjection);
}

float4 vs_silhouette_unskinned(float4 position : POSITION) : POSITION
{
    return mul(position, WorldViewProjection);
}

float4 ps_silhouette() : COLOR
{
    return 1.0f;
}

technique silhouette
{
    pass P0
    {
        OPAQUE_STATES
        VertexShader = compile vs_3_0 vs_silhouette_skinned();
        PixelShader = compile ps_3_0 ps_silhouette();
    }
}
technique silhouette_unskinned
{
    pass P0
    {
        OPAQUE_STATES
        VertexShader = compile vs_3_0 vs_silhouette_unskinned();
        PixelShader = compile ps_3_0 ps_silhouette();
    }
}

float Transparency : global;
float4 FadeColor : global;

float4 ps_fade(VS_OUTPUT IN) : COLOR
{
    float4 color = ps_main(IN);
    color.xyz = lerp(color.xyz, FadeColor.xyz, FadeColor.w);
    color.w = Transparency;
    return color;
}

#define FADE_STATES \
    ColorWriteEnable = 15; \
    CullMode = CW; \
    SrcBlend = SrcAlpha; \
    DestBlend = InvSrcAlpha; \
    AlphaBlendEnable = true; \
    AlphaTestEnable = false; \
    ZEnable = true; \
    ZWriteEnable = true; \
    ZFunc = LessEqual;

technique fade
{
    pass P0
    {
        FADE_STATES
        VertexShader = compile vs_3_0 vs_skinned();
        PixelShader = compile ps_3_0 ps_fade();
    }
}
technique fade_unskinned
{
    pass P0
    {
        FADE_STATES
        VertexShader = compile vs_3_0 vs_unskinned();
        PixelShader = compile ps_3_0 ps_fade();
    }
}
