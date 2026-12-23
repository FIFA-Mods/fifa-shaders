// lightmapgen_shadow.fx
// build: fxc /T fx_2_0 /Op /Gec (9.29.952.3111) - output is byte-identical to the FIFA 14 .fxo

#define DEFAULT_SAMPLER_STATES BorderColor = 0; MipMapLodBias = 0; MaxMipLevel = 0; MaxAnisotropy = 1;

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

float4x4 World : World;
float4x4 LightViewProj1 : LightViewProj1;
float2 map_bias : global;

struct VS_INPUT
{
    float4 position : POSITION;
    float4 uv : TEXCOORD0;
};

struct VS_OUTPUT
{
    float4 position : POSITION;
    float2 uv : TEXCOORD0;
    float4 depth : TEXCOORD1; // copy of the position
};

VS_OUTPUT vs_main(VS_INPUT IN)
{
    VS_OUTPUT OUT;
    float4 worldPos = mul(IN.position, World);
    float4 pos = mul(worldPos, LightViewProj1);
    pos.z += map_bias.x * pos.w;
    OUT.position = pos;
    OUT.depth = pos;
    OUT.uv = IN.uv.xy;
    return OUT;
}

// depth plus a bias that grows with the slope
float biased_depth(float4 pos)
{
    float depth = pos.z / pos.w;
    return map_bias.y * max(abs(ddx(depth)), abs(ddy(depth))) + depth;
}

float4 ps_solid(VS_OUTPUT IN) : COLOR
{
    return float4(biased_depth(IN.depth), 0.0f, 0.0f, 0.0f);
}

float4 ps_alphakill(VS_OUTPUT IN) : COLOR
{
    float depth = biased_depth(IN.depth);
    float4 color = tex2D(diffuseTextureSampler, IN.uv);
    clip(color.wwww - 224.0f / 255.0f);
    return float4(depth, color.yzw);
}

float4 ps_alpha(VS_OUTPUT IN) : COLOR
{
    float depth = biased_depth(IN.depth);
    float4 color = tex2D(diffuseTextureSampler, IN.uv);
    clip(color.wwww - 1.0f / 255.0f);
    return float4(depth, color.yzw);
}

technique solid
{
    pass p0
    {
        CullMode = None;
        AlphaBlendEnable = false;
        AlphaTestEnable = false;
        ZEnable = true;
        ZWriteEnable = true;
        ZFunc = Less;
        ColorWriteEnable = 15;
        VertexShader = compile vs_3_0 vs_main();
        PixelShader = compile ps_3_0 ps_solid();
    }
}
technique alphakill
{
    pass p0
    {
        CullMode = None;
        AlphaBlendEnable = false;
        AlphaTestEnable = true;
        AlphaRef = 224;
        AlphaFunc = Greater;
        ZEnable = true;
        ZWriteEnable = true;
        ZFunc = Less;
        ColorWriteEnable = 15;
        VertexShader = compile vs_3_0 vs_main();
        PixelShader = compile ps_3_0 ps_alphakill();
    }
}
technique alphacolor
{
    pass p0
    {
        CullMode = None;
        AlphaBlendEnable = true;
        SeparateAlphaBlendEnable = true;
        SrcBlend = One;
        DestBlend = Zero;
        SrcBlendAlpha = Zero;
        DestBlendAlpha = InvSrcAlpha;
        AlphaTestEnable = true;
        AlphaRef = 0;
        AlphaFunc = Greater;
        ZEnable = true;
        ZWriteEnable = false;
        ZFunc = Less;
        ColorWriteEnable = 15;
        VertexShader = compile vs_3_0 vs_main();
        PixelShader = compile ps_3_0 ps_alpha();
    }
}
technique alphadepth
{
    pass p0
    {
        CullMode = None;
        AlphaBlendEnable = false;
        AlphaTestEnable = true;
        SeparateAlphaBlendEnable = false;
        AlphaRef = 0;
        AlphaFunc = Greater;
        ZEnable = true;
        ZWriteEnable = true;
        ZFunc = Less;
        ColorWriteEnable = 15;
        VertexShader = compile vs_3_0 vs_main();
        PixelShader = compile ps_3_0 ps_alpha();
    }
}
