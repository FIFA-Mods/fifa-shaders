// adboarddigitalglowambient.fx
// build: fxc /T fx_2_0 /Op /Gec (9.29.952.3111) - output is byte-identical to the FIFA 14 .fxo

#define DEFAULT_SAMPLER_STATES BorderColor = 0; MipMapLodBias = 0; MaxMipLevel = 0; MaxAnisotropy = 1;

float4 env_mix_aux : global = { 0.5f, 2.2f, 0.0f, 0.1f };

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

float4 PixelOutputConstants : global;

texture incandescenceMap : textures < string scope = "material"; >;
sampler2D incandescenceMapSampler : textures < string Texture = "incandescenceMap"; > = sampler_state
{
    DEFAULT_SAMPLER_STATES
    Texture = <incandescenceMap>;
    MinFilter = Anisotropic;
    MagFilter = Linear;
    MipFilter = Linear;
    AddressU = Wrap;
    AddressV = Wrap;
    MaxAnisotropy = 8;
};

float4x4 World : World;
float4x4 WorldViewProjection : WorldViewProjection;
float4 adboard_scroll : global;
float2 adboard_fade : global = { 1.0f, 1.0f };
float3 adboard_ledintensity : global = { 1.0f, 0.5f, 0.05f };
float adboard_numrows : global = 16.0f;
float2 adboard_ledgroundglow : global = { 5.5f, 1.0f };

struct VS_INPUT
{
    float4 position : POSITION;
    float4 uv0      : TEXCOORD0;
};

struct VS_OUTPUT
{
    float4 position   : POSITION;
    float4 uv         : TEXCOORD0; // xy = scrolled, z = u, w = row
};

VS_OUTPUT vs_main(VS_INPUT IN)
{
    VS_OUTPUT OUT;
    OUT.position = mul(float4(IN.position.xyz, 1.0f), WorldViewProjection);
    OUT.uv.w = IN.uv0.y * adboard_numrows;
    OUT.uv.xy = IN.uv0.xy + adboard_scroll.zw;
    OUT.uv.z = IN.uv0.x;
    return OUT;
}

#define TEXTURE_SIZE float2(512.0f, 1024.0f)

// mip level the hardware would select
float mip_level(float2 uv)
{
    float2 dx = ddx(uv * TEXTURE_SIZE);
    float2 dy = ddy(uv * TEXTURE_SIZE);
    float2 d = dx * dx + dy * dy;
    return max(0.5f * log2(max(d.x, d.y)), 0.0f);
}

float4 ps_main(VS_OUTPUT IN) : COLOR
{
    // glow of the LEDs on the ground: always sample the blurry mip level adboard_ledgroundglow.x
    float level = mip_level(IN.uv.xy);
    float bias = max(-14.0f, -level) + adboard_ledgroundglow.x;
    float3 color = tex2Dbias(diffuseTextureSampler, float4(IN.uv.xy, 0.0f, bias)).xyz;
    color = color * color * adboard_fade.x * adboard_fade.y;

    // fades out along the row and at both ends
    float edge = saturate((1.0f - abs(IN.uv.z - 0.5f) * 2.0f) * 8.0f);
    float row = frac(IN.uv.w);
    float glow = saturate(lerp(row, row * edge, 0.7f));
    color *= glow * glow * adboard_ledgroundglow.y;
    color *= color;
    return float4(sqrt(color * PixelOutputConstants.x), 0.0f);
}

technique textured
{
    pass P0
    {
        ColorWriteEnable = 7;
        CullMode = CW;
        SrcBlend = One;
        DestBlend = One;
        AlphaBlendEnable = true;
        AlphaTestEnable = false;
        ZEnable = true;
        ZWriteEnable = false;
        ZFunc = LessEqual;
        VertexShader = compile vs_3_0 vs_main();
        PixelShader = compile ps_3_0 ps_main();
    }
}
