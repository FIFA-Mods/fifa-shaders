// socks.fx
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

// *Bound(s): xy = min uv, zw = max uv of the area on the kit texture
float Blended_Wrinkle_Map_Selector : global = 1.0f;
float enableSelfShadowing : global = 0.0f;
float4 EyePt : EyePt;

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

texture specularMap : textures < string scope = "material"; >;
sampler2D specularMapSampler : textures < string Texture = "specularMap"; > = sampler_state
{
    DEFAULT_SAMPLER_STATES
    Texture = <specularMap>;
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = Linear;
    AddressU = Wrap;
    AddressV = Wrap;
};

texture occlusionMap : textures < string scope = "material"; >;
sampler2D occlusionMapSampler : textures < string Texture = "occlusionMap"; > = sampler_state
{
    DEFAULT_SAMPLER_STATES
    Texture = <occlusionMap>;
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

// jersey and shorts blend between wrinkle maps stored in a volume texture, the others use a plain 2D map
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
    AddressW = Clamp;
};

texture weavePatternNormalMap : textures < string scope = "material"; >;
sampler2D weavePatternNormalMapSampler : textures < string Texture = "weavePatternNormalMap"; > = sampler_state
{
    DEFAULT_SAMPLER_STATES
    Texture = <weavePatternNormalMap>;
    MinFilter = Point;
    MagFilter = Point;
    MipFilter = Linear;
    AddressU = Wrap;
    AddressV = Wrap;
    AddressW = Clamp;
};

texture tex_decalmap : textures < string scope = "material"; >;
sampler2D tex_decalmapSampler : textures < string Texture = "tex_decalmap"; > = sampler_state
{
    DEFAULT_SAMPLER_STATES
    Texture = <tex_decalmap>;
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = Linear;
    AddressU = Border;
    AddressV = Border;
};

texture jerseyNumberShirt_Tens : textures < string scope = "material"; >;
sampler2D jerseyNumberShirt_TensSampler : textures < string Texture = "jerseyNumberShirt_Tens"; > = sampler_state
{
    DEFAULT_SAMPLER_STATES
    Texture = <jerseyNumberShirt_Tens>;
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = Linear;
    AddressU = Border;
    AddressV = Border;
};

texture jerseyNumberShirt_Units : textures < string scope = "material"; >;
sampler2D jerseyNumberShirt_UnitsSampler : textures < string Texture = "jerseyNumberShirt_Units"; > = sampler_state
{
    DEFAULT_SAMPLER_STATES
    Texture = <jerseyNumberShirt_Units>;
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = Linear;
    AddressU = Border;
    AddressV = Border;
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

float4 jerseyCustomColorPri : global = { 1.0f, 0.0f, 0.0f, 1.0f };
float4 jerseyCustomColorSec : global = { 0.0f, 1.0f, 0.0f, 1.0f };
float4 jerseyCustomColorTer : global = { 0.0f, 0.0f, 1.0f, 1.0f };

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

// tangent space normal map sample to world space normal
float3 world_normal(VS_OUTPUT IN, float2 nmap)
{
    float3 n;
    n.xy = (nmap * 2.0f - 1.0f) * mtl_param_1.y;
    n.z = 1.0f;
    n = normalize(n);
    return normalize(mul(n, float3x3(IN.tangent, IN.binormal, IN.normal)));
}

// stadium shadow: position projected to the ground along the coverage light direction
float stadium_coverage(float3 worldPos)
{
    float2 pos = (-worldPos.y / coveragemap_param_0.y) * coveragemap_param_0.zx + worldPos.zx;
    return pow(tex2D(coverageMapSampler, pos / PITCH_COVERAGE_SIZE + 0.5f).x, coveragemap_param_1.x);
}

// uv inside the bounds rectangle (xy = min, zw = max)
float2 bounds_uv(float2 uv, float4 bounds)
{
    return (uv - bounds.xy) / (bounds.zw - bounds.xy);
}

float2 sample_wrinkle(float2 uv)
{
    return tex2D(wrinkleMapSampler, uv).wy;
}

// cloth weave: 4 patterns side by side in one texture, picked by the specular map (select = 0..1)
float sample_weave(float2 uv, float select)
{
    float pattern = (int)(select * 4.0f);
    float2 weaveUV = uv * float2(60.0f, 45.0f);
    weaveUV.x = frac(weaveUV.x) * 0.25f + pattern * 0.25f;
    return tex2D(weavePatternNormalMapSampler, weaveUV).x;
}

// decals, numbers and base textures are stored with gamma 2.0
float4 to_linear(float4 c)
{
    c.xyz *= c.xyz;
    return c;
}

// environment diffuse (RGB / A encoded cube map); light from below fades out between 1x and 2x envLgt_param_1.w height
float3 env_diffuse(float3 N, float height)
{
    float4 envDiff = texCUBE(envDiffuseTextureSampler, N);
    float3 env = envDiff.xyz / envDiff.w + envLgt_param_1.y;
    env = lerp(env, luminance(env), envLgt_param_1.x);
    return env * (1.0f - saturate(-N.y) * saturate((height - envLgt_param_1.w) / envLgt_param_1.w));
}

float4 shade_kit(VS_OUTPUT IN, float3 albedo)
{
    float3 N = world_normal(IN, sample_wrinkle(IN.uv));
    float3 V = IN.view;
    float3 L = normalize(-keyLgt_param_0.xyz);
    float3 H = normalize(L + V);

    float shadowScale = shadow_param_0.w * 0.125f;
    float coverage = stadium_coverage(IN.worldPos.xyz);
    float shadow = 1.0f;
    if (selfShadowEnable > 0)
        shadow = saturate(1.0f - dot(shadow_pcf(IN.shadowPos.xyz), shadowScale));
    float envExp = mtl_param_2.x * envLgt_param_0.z * 0.05f;

    // x = key light, y = environment
    float2 diff, spec;

    // key light (keyLgt_param_3: x = diffuse wrap, y = diffuse exponent, w = specular exponent scale)
    float NdotL = dot(normalize(L * keyLgt_param_3.x + N), L);
    float NdotH = saturate(dot(H, N));
    float4 key = lit(NdotL, NdotH, mtl_param_2.x * keyLgt_param_3.w);
    diff.x = pow(key.y, keyLgt_param_3.y) * shadow * coverage;
    spec.x = key.z * shadow * coverage;

    // ambient occlusion and (full detail only) cloth weave: both darken the final colour
    float4 specMap = tex2D(specularMapSampler, IN.uv);
    float occlusion = pow(tex2D(occlusionMapSampler, IN.uv).x, mtl_param_2.z);
    float weave = sample_weave(IN.uv, specMap.y);
    float specMask = specMap.x * weave * mtl_param_2.y;
    float2 occ = saturate(float2(diff.x, 0.42f) + float2(occlusion, weave));
    float ao = occ.x * occ.y;

    // environment specular (RGB / A encoded cube map)
    float4 envSpec = texCUBE(envSpecTextureSampler, normalize(reflect(-V, N)));
    envSpec.xyz /= envSpec.w;
    float envPow = pow(luminance(envSpec.xyz), envExp);
    float fresnel = lerp(envLgt_param_1.z, 1.0f, 1.0f - abs(dot(N, V)));
    diff.y = 1.0f;
    spec.y = envPow * envLgt_param_0.y * saturate(1.0f - fresnel) + envPow * saturate(fresnel);

    spec *= diff;
    float3 specColor = keyLgt_param_2.xyz * (spec.x * keyLgt_param_2.w) + envSpec.xyz * (spec.y * envLgt_param_0.x);
    specColor *= specMask;

    diff *= float2(keyLgt_param_1.w, envLgt_param_0.w);
    float3 diffColor = keyLgt_param_1.xyz * diff.x + env_diffuse(N, IN.worldPos.y) * diff.y;

    albedo += mtl_param_0.xyz * mtl_param_2.w;
    float3 color = diffColor * albedo * mtl_param_1.x + specColor;
    return float4(sqrt(color * ao), 0.0f);
}

// ---------------------------------------------------------------- pass states

#define OPAQUE_STATES \
    ColorWriteEnable = 15; \
    CullMode = CW; \
    AlphaTestEnable = false; \
    AlphaBlendEnable = false; \
    ZEnable = true; \
    ZWriteEnable = true; \
    ZFunc = LessEqual;

// the base texture channels are the masks of the three kit colours
float3 kit_albedo(float2 uv)
{
    float3 base = to_linear(tex2D(diffuseTextureSampler, uv)).xyz;
    return mul(base, float3x3(jerseyCustomColorPri.xyz, jerseyCustomColorSec.xyz, jerseyCustomColorTer.xyz));
}

float4 ps_main(VS_OUTPUT IN) : COLOR
{
    return shade_kit(IN, kit_albedo(IN.uv));
}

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
