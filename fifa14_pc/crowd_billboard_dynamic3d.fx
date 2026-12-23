// crowd_billboard_dynamic3d.fx
// build: fxc /T fx_2_0 /Op /Gec (9.29.952.3111) - output is byte-identical to the FIFA 14 .fxo

#define DEFAULT_SAMPLER_STATES BorderColor = 0; MipMapLodBias = 0; MaxMipLevel = 0; MaxAnisotropy = 1;

float4 PixelOutputConstants : crowd_onscreen;
float4x4 ViewProjection : ViewProjection;
shared float4 quad[4] : crowd_onscreen < bool unmanaged = 1; string aliasSemantic = "crowd_onscreen"; >;
shared float4 tex_offsets[4] : crowd_onscreen < bool unmanaged = 1; string aliasSemantic = "crowd_onscreen"; >;
shared float4 billboard_uvs[64] : crowd_onscreen < bool unmanaged = 1; string aliasSemantic = "crowd_onscreen"; >;

texture imposterTexture : textures < string scope = "material"; >;
sampler3D imposterTextureSampler : textures < string Texture = "imposterTexture"; > = sampler_state
{
    DEFAULT_SAMPLER_STATES
    Texture = <imposterTexture>;
    AddressW = Clamp;
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = Point;
    AddressU = Clamp;
    AddressV = Clamp;
    MipMapLodBias = -0.5f;
};

float4 imposterColors[10] = { 0.0f, 0.0f, 0.0f, 0.0f, 0.0f, 0.0f, 0.0f, 0.0f, 1.0f, 1.0f, 1.0f, 1.0f, 0.6f, 0.6f, 0.6f, 1.0f, 0.4f, 0.4f, 0.4f, 1.0f, 0.1f, 0.1f, 0.1f, 1.0f, 1.0f, 0.0f, 0.0f, 1.0f, 1.0f, 0.5f, 0.0f, 1.0f, 0.0f, 0.0f, 1.0f, 1.0f, 0.0f, 0.5f, 1.0f, 1.0f };
float gradient[4] = { 1.0f, 1.0f, 0.5f, 0.5f };

struct VS_INPUT
{
    uint corner : TEXCOORD0; // 0..3
    float4 position : TEXCOORD1; // w = brightness
    uint4 person : TEXCOORD2; // x = billboard, yzw = colour 0..255
    float4 light : TEXCOORD3;
};

struct VS_OUTPUT
{
    float4 position : POSITION;
    float3 uv : TEXCOORD0;
    float4 color : TEXCOORD1; // w = light without the colour of the person
};

VS_OUTPUT vs_main(VS_INPUT IN)
{
    VS_OUTPUT OUT;
    float3 pos = IN.position.xyz + quad[IN.corner].xyz;
    OUT.position = mul(float4(pos, 1.0f), ViewProjection);
    float4 uvs = billboard_uvs[IN.person.x];
    OUT.uv.xy = uvs.z * tex_offsets[IN.corner].xy + uvs.xy;
    OUT.uv.z = uvs.w;
    float3 light = PixelOutputConstants.x * IN.light.xyz * (2.0f / 255.0f);
    OUT.color = float4(light * IN.person.yzw * (1.0f / 255.0f), light.x);
    return OUT;
}

float4 ps_main(VS_OUTPUT IN) : COLOR
{
    // bright alpha marks the areas that take the colour of the person
    float4 imposter = tex3D(imposterTextureSampler, IN.uv);
    return float4(imposter.xyz * (0.5476f - imposter.w >= 0.0f ? IN.color.w : IN.color.xyz), imposter.w);
}

struct VS_OUTPUT_FLAT
{
    float4 position : POSITION;
    float3 color : TEXCOORD0;
    float3 light : TEXCOORD2;
};

// x = blend factor, y = pair of colours in imposterColors
float2 billboard_gradient(uint index)
{
    float2 g;
    if (index < 1)
        g = 0.0f;
    else if (index < 24)
    {
        g.x = (index - 1) % 23 * (1.0f / 23.0f);
        g.y = 1.0f;
    }
    else if (index < 32)
    {
        g.x = (index - 24) % 8 * (1.0f / 8.0f);
        g.y = 2.0f;
    }
    else if (index < 48)
    {
        g.x = (index - 32) % 16 * (1.0f / 15.0f);
        g.y = 3.0f;
    }
    else
    {
        g.x = (index - 48) % 16 * (1.0f / 16.0f);
        g.y = 4.0f;
    }
    return g;
}

VS_OUTPUT_FLAT vs_flat(VS_INPUT IN)
{
    VS_OUTPUT_FLAT OUT;
    float3 pos = IN.position.xyz + quad[IN.corner].xyz;
    OUT.position = mul(float4(pos, 1.0f), ViewProjection);
    float2 g = billboard_gradient(IN.person.x);
    int pair = g.y * 2.0f;
    OUT.color = lerp(imposterColors[pair].xyz, imposterColors[pair + 1].xyz, g.x) * gradient[IN.corner];
    OUT.light = IN.position.w * IN.light.xyz * PixelOutputConstants.x;
    return OUT;
}

float4 ps_flat(VS_OUTPUT_FLAT IN) : COLOR
{
    return float4(IN.color * IN.light.x, 0.5f);
}

technique textured
{
    pass P0
    {
        ColorWriteEnable = 7;
        CullMode = None;
        AlphaBlendEnable = false;
        AlphaTestEnable = true;
        AlphaRef = 70;
        AlphaFunc = Greater;
        ZEnable = true;
        ZWriteEnable = true;
        ZFunc = LessEqual;
        VertexShader = compile vs_3_0 vs_main();
        PixelShader = compile ps_3_0 ps_main();
    }
}
technique flat
{
    pass P0
    {
        ColorWriteEnable = 7;
        CullMode = None;
        AlphaBlendEnable = false;
        AlphaTestEnable = true;
        AlphaRef = 70;
        AlphaFunc = Greater;
        ZEnable = true;
        ZWriteEnable = true;
        ZFunc = LessEqual;
        VertexShader = compile vs_3_0 vs_flat();
        PixelShader = compile ps_3_0 ps_flat();
    }
}
