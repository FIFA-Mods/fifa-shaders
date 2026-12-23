// texcomp.fx
// build: fxc /T fx_2_0 /Op /Gec (9.29.952.3111) - output is byte-identical to the FIFA 14 .fxo

#define DEFAULT_SAMPLER_STATES BorderColor = 0; MipMapLodBias = 0; MaxMipLevel = 0; MaxAnisotropy = 1;

texture texcomp_tex0 : textures < string scope = "material"; >;
sampler2D sampler0 : textures < string Texture = "texcomp_tex0"; > = sampler_state
{
    DEFAULT_SAMPLER_STATES
    Texture = <texcomp_tex0>;
    MinFilter = Point;
    MagFilter = Point;
    MipFilter = Point;
    AddressU = Clamp;
    AddressV = Clamp;
    AddressW = Clamp;
};

texture texcomp_tex1 : textures < string scope = "material"; >;
sampler2D sampler1 : textures < string Texture = "texcomp_tex1"; > = sampler_state
{
    DEFAULT_SAMPLER_STATES
    Texture = <texcomp_tex1>;
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = Linear;
    AddressU = Border;
    AddressV = Border;
    BorderColor = 0;
};

float2 HalfTexelOffset : global;
float4 recolorCustomColorPri : global = { 1.0f, 0.0f, 0.0f, 1.0f };
float4 recolorCustomColorSec : global = { 0.0f, 1.0f, 0.0f, 1.0f };
float4 recolorCustomColorTer : global = { 0.0f, 0.0f, 1.0f, 1.0f };
float4 recolourMult : global = { 1.0f, 1.0f, 1.0f, 1.0f };
float4 samplerBounds0 : global = { 0.0f, 0.0f, 1.0f, 1.0f };
float4 samplerBounds1 : global = { 0.0f, 0.0f, 1.0f, 1.0f };

struct VS_OUTPUT
{
    float4 position : POSITION;
    float2 uv : TEXCOORD0;
};

// full screen quad: xy = position, zw = uv
VS_OUTPUT vs_main(float4 quad : POSITION)
{
    VS_OUTPUT OUT;
    OUT.position = float4(quad.xy, 0.0f, 1.0f);
    OUT.uv = quad.zw;
    return OUT;
}

// part of a texture: bounds = left, top, right, bottom
float2 bounded_uv(float2 uv, float4 bounds)
{
    return (uv - bounds.xy) / (bounds.zw - bounds.xy);
}

float4 ps_main(VS_OUTPUT IN) : COLOR
{
    float2 uv = IN.uv + HalfTexelOffset;

    // first texture: masks for the three custom colours
    float4 result = tex2D(sampler0, bounded_uv(uv, samplerBounds0));
    result.xyz = mul(result.xyz, float3x3(recolorCustomColorPri.xyz, recolorCustomColorSec.xyz, recolorCustomColorTer.xyz));

    // second texture on top
    float4 top = tex2D(sampler1, bounded_uv(uv, samplerBounds1));
    result.xyz = lerp(result.xyz, top.xyz * recolourMult.xyz, top.w);
    return result;
}

technique simple
{
    pass P0
    {
        ZEnable = false;
        ZWriteEnable = false;
        CullMode = None;
        AlphaBlendEnable = false;
        VertexShader = compile vs_2_0 vs_main();
        PixelShader = compile ps_2_0 ps_main();
    }
}
