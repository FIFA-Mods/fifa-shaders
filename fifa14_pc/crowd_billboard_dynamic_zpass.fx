// crowd_billboard_dynamic_zpass.fx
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

float4 imposterColors[10] = { 0.0f, 0.0f, 0.0f, 0.0f, 0.0f, 0.0f, 0.0f, 0.0f, 1.0f, 1.0f, 1.0f, 1.0f, 0.6f, 0.6f, 0.6f, 1.0f, 0.4f, 0.4f, 0.4f, 1.0f, 0.1f, 0.1f, 0.1f, 1.0f, 1.0f, 0.0f, 0.0f, 1.0f, 1.0f, 0.5f, 0.0f, 1.0f, 0.0f, 0.0f, 1.0f, 1.0f, 0.0f, 0.5f, 1.0f, 1.0f };
float gradient[4] = { 1.0f, 1.0f, 0.5f, 0.5f };

struct VS_INPUT
{
    uint corner : TEXCOORD0; // 0..3
    float4 position : TEXCOORD1;
    uint4 person : TEXCOORD2; // x = billboard
};

struct VS_OUTPUT
{
    float4 position : POSITION;
    float2 uv : TEXCOORD0;
    float4 depth : TEXCOORD1;
};

VS_OUTPUT vs_main(VS_INPUT IN)
{
    VS_OUTPUT OUT;
    float4 uvs = billboard_uvs[IN.person.x];
    OUT.uv = uvs.z * tex_offsets[IN.corner].xy + uvs.xy;
    float3 pos = IN.position.xyz + quad[IN.corner].xyz;
    OUT.position = mul(float4(pos, 1.0f), ViewProjection);
    OUT.depth = OUT.position;
    return OUT;
}

float4 ps_main(VS_OUTPUT IN) : COLOR
{
    float4 result = tex2D(imposterTextureSampler, IN.uv).w;
    clip(result - 80.0f / 255.0f);
    result *= float4(0.0f, 0.0f, 0.0f, 1.0f);
    result.x = IN.depth.z / IN.depth.w;
    return result;
}

technique zpass
{
    pass P0
    {
        ColorWriteEnable = 7;
        CullMode = None;
        AlphaBlendEnable = false;
        AlphaTestEnable = true;
        AlphaRef = 32;
        AlphaFunc = Greater;
        ZEnable = true;
        ZWriteEnable = true;
        ZFunc = LessEqual;
        VertexShader = compile vs_3_0 vs_main();
        PixelShader = compile ps_3_0 ps_main();
    }
}
