// crowd_billboard.fx
// build: fxc /T fx_2_0 /Op /Gec (9.29.952.3111) - output is byte-identical to the FIFA 14 .fxo

#define DEFAULT_SAMPLER_STATES BorderColor = 0; MipMapLodBias = 0; MaxMipLevel = 0; MaxAnisotropy = 1;

float4 PixelOutputConstants : crowd_onscreen;
float4x4 ViewProjection : ViewProjection;
shared float4 quad[4] : crowd_onscreen < bool unmanaged = 1; string aliasSemantic = "crowd_onscreen"; >;
shared float4 tex_offsets[4] : crowd_onscreen < bool unmanaged = 1; string aliasSemantic = "crowd_onscreen"; >;
shared float4 billboard_uvs[64] : crowd_onscreen < bool unmanaged = 1; string aliasSemantic = "crowd_onscreen"; >;

texture imposterTexture : textures < string scope = "material"; >;
sampler2D imposterTextureSampler : textures < string Texture = "imposterTexture"; > = sampler_state
{
    DEFAULT_SAMPLER_STATES
    Texture = <imposterTexture>;
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = Point;
    AddressU = Clamp;
    AddressV = Clamp;
    MipMapLodBias = -0.5f;
};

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
    float2 uv : TEXCOORD0;
    float3 color : TEXCOORD1;
    float3 light : TEXCOORD2;
};

VS_OUTPUT vs_main(VS_INPUT IN)
{
    VS_OUTPUT OUT;
    float3 pos = IN.position.xyz + quad[IN.corner].xyz;
    OUT.position = mul(float4(pos, 1.0f), ViewProjection);
    OUT.uv = billboard_uvs[IN.person.x].xy + tex_offsets[IN.corner].xy;
    float3 light = PixelOutputConstants.x * IN.light.xyz * (2.0f / 255.0f);
    OUT.color = light * IN.person.yzw * (1.0f / 255.0f);
    OUT.light = light;
    return OUT;
}

float4 ps_main(VS_OUTPUT IN) : COLOR
{
    // bright alpha marks the areas that take the colour of the person
    float4 imposter = tex2D(imposterTextureSampler, IN.uv);
    return float4(imposter.xyz * (0.5476f - imposter.w >= 0.0f ? IN.light.x : IN.color.xyz), imposter.w);
}

struct VS_OUTPUT_FLAT
{
    float4 position : POSITION;
    float3 color : TEXCOORD0;
    float3 light : TEXCOORD2;
};

// average colour of a billboard, used instead of the texture
float3 billboard_color(float index)
{
    float3 color;
    if (index < 1.0f)
        color = float3(0.3f, 0.4f, 0.8f);
    else if (index < 32.0f)
        color = (index - 16.0f) / 32.0f + 0.75f;
    else if (index < 48.0f)
        color = ((index - 40.0f) * 0.0875f + 1.0f) * float3(0.8f, 0.5f, 0.3f);
    else
        color = ((index - 56.0f) * 0.0875f + 1.0f) * float3(0.5f, 0.8f, 0.3f);
    return color;
}

VS_OUTPUT_FLAT vs_flat(VS_INPUT IN)
{
    VS_OUTPUT_FLAT OUT;
    float3 pos = IN.position.xyz + quad[IN.corner].xyz;
    OUT.position = mul(float4(pos, 1.0f), ViewProjection);
    OUT.color = billboard_color(IN.person.x) + tex_offsets[IN.corner].y;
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
