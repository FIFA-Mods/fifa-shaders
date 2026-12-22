// hair.fx
// build: fxc /T fx_2_0 /Op /Gec (9.29.952.3111) - output is byte-identical to the FIFA 14 .fxo

#define DEFAULT_SAMPLER_STATES BorderColor = 0; MipMapLodBias = 0; MaxMipLevel = 0; MaxAnisotropy = 1;

float4 coveragemap_param_0 : global = { 0.0f, 1.0f, 0.0f, 0.0f };
float4 coveragemap_param_1 : global = { 1.0f, 1.0f, 0.0f, 0.0f };
float4 envLgt_param_0 : global = { 5e+01f, 0.0065f, 0.0001f, 1.136f };
float4 envLgt_param_1 : global = { 0.0f, 0.036f, -3.0f, 155.8f };
float4 keyLgt_param_0 : global = { -1.0f, 1.0f, 0.0f, 0.0f };
float4 keyLgt_param_1 : global = { 1.0f, 1.0f, 1.0f, 1.156f };
float4 keyLgt_param_2 : global = { 1.0f, 1.0f, 1.0f, 1.0f };
float4 keyLgt_param_3 : global = { 0.039f, 1.212f, 0.0f, 39.61f };
float4 mtl_param_0 : global = { 0.82f, 0.38294f, 0.38294f, 0.0f };
float4 mtl_param_1 : global = { 1.247f, 0.4416f, 0.0f, 0.0f };
float4 mtl_param_2 : global = { 46.36f, 0.2727f, 1.0f, 1.0f };
float4 shadow_param_0 : global = { 1.0f, 0.017f, 0.0f, 0.0f };
float4 hair_param_0 : global = { 1.0f, 0.0f, 0.0f, 0.0f };
float4 hair_param_1 : global = { 1.0f, 1.0f, 1.0f, 1.0f };
float4 hair_param_2 : global = { 1.0f, 1.0f, 1.0f, 1.0f };
float4 EyePt : EyePt;
float enableSelfShadowing : global;
float4 hairColor : global = { 0.5f, 0.5f, 0.5f, 1.0f };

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

texture specAlphaMap : textures < string scope = "material"; >;
sampler2D specAlphaMapSampler : textures < string Texture = "specAlphaMap"; > = sampler_state
{
    DEFAULT_SAMPLER_STATES
    Texture = <specAlphaMap>;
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

float4 PixelOutputConstants : global;
float4x4 ViewInverse : ViewInverse;
float4x4 World : World;
float4x4 WorldViewProjection : WorldViewProjection;
shared float4 Joint[192] : Skinning < bool unmanaged = 1; string aliasSemantic = "Skinning"; >;

// ---------------------------------------------------------------- vertex shaders

struct VS_INPUT
{
    float4 position     : POSITION; // w = multiplies the final colour
    float4 normal       : NORMAL;
    float4 tangent      : TANGENT;
    float4 uv0          : TEXCOORD0;
    float4 uv1          : TEXCOORD1;
    float4 blendWeight  : BLENDWEIGHT;
    float4 blendIndices : BLENDINDICES;
};

struct VS_OUTPUT
{
    float4 position  : POSITION;
    float3 normal    : TEXCOORD0;
    float3 view      : TEXCOORD1;
    float4 worldPos  : TEXCOORD2;
    float4 uv        : TEXCOORD3; // xy = hair texture, zw = alpha
    float3 tangent   : TEXCOORD4;
    float occlusion  : COLOR0;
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

VS_OUTPUT vs_main(VS_INPUT IN)
{
    VS_OUTPUT OUT;
    float4x3 m = skin_matrix(IN.blendWeight, IN.blendIndices);
    OUT.normal = mul(IN.normal.xyz, (float3x3)m);
    OUT.tangent = mul(IN.tangent.xyz, (float3x3)m);
    float4 pos = float4(mul(float4(IN.position.xyz, 1.0f), m), 1.0f);
    OUT.position = mul(pos, WorldViewProjection);
    OUT.worldPos = pos;
    OUT.view = normalize(EyePt.xyz - pos.xyz);
    OUT.uv = float4(IN.uv0.xy, IN.uv1.xy);
    OUT.occlusion = IN.position.w;
    return OUT;
}

struct VS_INPUT_ALPHA
{
    float4 position     : POSITION;
    float4 uv1          : TEXCOORD1;
    float4 blendWeight  : BLENDWEIGHT;
    float4 blendIndices : BLENDINDICES;
};

struct VS_OUTPUT_ALPHA
{
    float4 position : POSITION;
    float2 uv       : TEXCOORD0;
};

VS_OUTPUT_ALPHA vs_alpha(VS_INPUT_ALPHA IN)
{
    VS_OUTPUT_ALPHA OUT;
    float4x3 m = skin_matrix(IN.blendWeight, IN.blendIndices);
    OUT.position = mul(float4(mul(float4(IN.position.xyz, 1.0f), m), 1.0f), WorldViewProjection);
    OUT.uv = IN.uv1.xy;
    return OUT;
}

// ---------------------------------------------------------------- lighting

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
    float3 env = envDiff.xyz / envDiff.w;
    env = lerp(env, luminance(env), envLgt_param_1.x);
    return env * (1.0f - saturate(-N.y) * saturate((height - envLgt_param_1.w) / envLgt_param_1.w));
}

// hair_param_0.x selects the alpha channel of specAlphaMap
float hair_alpha(float2 uv)
{
    float4 specAlpha = tex2D(specAlphaMapSampler, uv);
    return hair_param_0.x > 0.0f ? specAlpha.z : specAlpha.x;
}

// overlay blend of the hair colour, switched by the green channel; specAlphaMap.y keeps the texture colour
float3 hair_albedo(float3 base, float2 uv)
{
    float3 overlay = base.y * base.y - 0.5f >= 0.0f ? 1.0f - 2.0f * (1.0f - base * base) * (1.0f - hairColor.xyz) : 2.0f * (base * base * hairColor.xyz);
    return lerp(overlay, base * base, tex2D(specAlphaMapSampler, uv).y);
}

// rim light: strongest at the silhouette and where the normal points up
float3 hair_rim(float3 albedo, float3 N, float3 V)
{
    float3 color = lerp(albedo, luminance(albedo), 0.5f) * hair_param_1.xyz;
    float rim = saturate(pow(N.y * 0.5f + 0.5f, 5)) * pow(1.0f - abs(dot(N, V)), hair_param_2.x) * hair_param_2.y;
    return rim * color;
}

// Kajiya-Kay highlight of a hair strand
float strand_specular(float3 T, float3 H, float exponent)
{
    float TdotH = dot(T, H);
    float sinTH = sqrt(1.0f - TdotH * TdotH);
    return smoothstep(-1.0f, 0.0f, TdotH) * pow(sinTH, exponent);
}

float4 ps_main(VS_OUTPUT IN) : COLOR
{
    float alpha = hair_alpha(IN.uv.zw);
    float4 base = tex2D(diffuseTextureSampler, IN.uv.xy);
    float3 albedo = hair_albedo(base.xyz, IN.uv.xy);

    // diffuseTexture.w varies the light from strand to strand; wrap: x = diffuse exponent, y = diffuse wrap
    float2 wrap = clamp(base.w + keyLgt_param_3.yx, 0.2f, 3.0f);
    float brightness = base.w + mtl_param_2.z;

    float3 N = IN.normal;
    float3 V = IN.view;
    float3 L = normalize(-keyLgt_param_0.xyz);
    float3 H = normalize(L + V);
    float3 T1 = normalize(IN.tangent + 0.15f);
    float3 T2 = normalize(IN.tangent + base.w * -0.5f);

    float coverage = stadium_coverage(IN.worldPos.xyz);
    float NdotL = saturate(dot(normalize(L * wrap.y + N), L));
    float diffuse = coverage * pow(NdotL, wrap.x);

    // two shifted highlights
    float specExp = keyLgt_param_3.w * mtl_param_2.x;
    float specular = strand_specular(T1, H, specExp * 0.1f) * (base.w * mtl_param_2.y);
    specular = strand_specular(T2, H, specExp) * brightness * keyLgt_param_2.w + specular;
    specular = specular * coverage * diffuse;
    float3 specColor = specular * (base.w * 0.3f + albedo);

    float3 rim = saturate(diffuse * hair_rim(albedo, N, V));

    float2 diff = float2(diffuse, 1.0f) * float2(keyLgt_param_1.w, envLgt_param_0.w);
    float3 diffColor = keyLgt_param_1.xyz * diff.x + env_diffuse(N, IN.worldPos.y) * diff.y;

    float3 color = diffColor * albedo * mtl_param_1.x + rim;
    color = color * brightness + specColor;
    return float4(sqrt(color * IN.occlusion), alpha);
}

float4 ps_alpha(VS_OUTPUT_ALPHA IN) : COLOR
{
    return hair_alpha(IN.uv);
}

float4 ps_silhouette(VS_OUTPUT_ALPHA IN) : COLOR
{
    return float4(1.0f, 1.0f, 1.0f, hair_alpha(IN.uv));
}

technique basic
{
    pass p0
    {
        ZWriteEnable = true;
        ZEnable = true;
        ZFunc = LessEqual;
        ColorWriteEnable = 7;
        CullMode = None;
        AlphaBlendEnable = false;
        SrcBlend = SrcAlpha;
        DestBlend = InvSrcAlpha;
        AlphaTestEnable = true;
        AlphaRef = 196;
        AlphaFunc = Greater;
        VertexShader = compile vs_3_0 vs_main();
        PixelShader = compile ps_3_0 ps_main();
    }
    pass p1
    {
        ZWriteEnable = false;
        ZEnable = true;
        ZFunc = LessEqual;
        ColorWriteEnable = 7;
        CullMode = None;
        AlphaBlendEnable = true;
        SrcBlend = SrcAlpha;
        DestBlend = InvSrcAlpha;
        AlphaTestEnable = true;
        AlphaRef = 196;
        AlphaFunc = LessEqual;
        VertexShader = compile vs_3_0 vs_main();
        PixelShader = compile ps_3_0 ps_main();
    }
    pass p2
    {
        ZWriteEnable = true;
        ZEnable = true;
        ZFunc = LessEqual;
        ColorWriteEnable = 0;
        CullMode = None;
        AlphaBlendEnable = false;
        SrcBlend = SrcAlpha;
        DestBlend = InvSrcAlpha;
        AlphaTestEnable = true;
        AlphaRef = 80;
        AlphaFunc = GreaterEqual;
        VertexShader = compile vs_3_0 vs_alpha();
        PixelShader = compile ps_3_0 ps_alpha();
    }
}
technique silhouette
{
    pass p0
    {
        ZWriteEnable = true;
        ZEnable = true;
        ZFunc = LessEqual;
        ColorWriteEnable = 7;
        CullMode = None;
        AlphaBlendEnable = false;
        SrcBlend = SrcAlpha;
        DestBlend = InvSrcAlpha;
        AlphaTestEnable = true;
        AlphaRef = 196;
        AlphaFunc = Greater;
        VertexShader = compile vs_3_0 vs_alpha();
        PixelShader = compile ps_3_0 ps_silhouette();
    }
    pass p1
    {
        ZWriteEnable = false;
        ZEnable = true;
        ZFunc = LessEqual;
        ColorWriteEnable = 7;
        CullMode = None;
        AlphaBlendEnable = true;
        SrcBlend = SrcAlpha;
        DestBlend = InvSrcAlpha;
        AlphaTestEnable = true;
        AlphaRef = 196;
        AlphaFunc = LessEqual;
        VertexShader = compile vs_3_0 vs_alpha();
        PixelShader = compile ps_3_0 ps_silhouette();
    }
}

float Transparency : global;
float4 FadeColor : global;

float4 ps_fade(VS_OUTPUT IN) : COLOR
{
    float4 color = ps_main(IN);
    color.xyz = lerp(color.xyz, FadeColor.xyz, FadeColor.w);
    color.w *= Transparency;
    return color;
}
technique fade
{
    pass p0
    {
        ZWriteEnable = true;
        ZEnable = true;
        ZFunc = LessEqual;
        ColorWriteEnable = 15;
        CullMode = None;
        AlphaBlendEnable = true;
        SrcBlend = SrcAlpha;
        DestBlend = InvSrcAlpha;
        AlphaTestEnable = true;
        AlphaRef = 196;
        AlphaFunc = Greater;
        VertexShader = compile vs_3_0 vs_main();
        PixelShader = compile ps_3_0 ps_fade();
    }
    pass p1
    {
        ZWriteEnable = false;
        ZEnable = true;
        ZFunc = LessEqual;
        ColorWriteEnable = 15;
        CullMode = None;
        AlphaBlendEnable = true;
        SrcBlend = SrcAlpha;
        DestBlend = InvSrcAlpha;
        AlphaTestEnable = true;
        AlphaRef = 196;
        AlphaFunc = LessEqual;
        VertexShader = compile vs_3_0 vs_main();
        PixelShader = compile ps_3_0 ps_fade();
    }
}
