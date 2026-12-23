// mipmaps.fx
// build: fxc /T fx_2_0 /Op /Gec (9.29.952.3111) - output is byte-identical to the FIFA 14 .fxo

texture mipmap_tex0 : fifarna < string name = "checker1.dds"; >;
sampler2D sampler0 : fifarna < string Texture = "mipmap_tex0"; string name = "checker1.dds"; > = sampler_state
{
    Texture = <mipmap_tex0>;
    MipFilter = Point;
    MinFilter = Linear;
    MagFilter = Linear;
    AddressU = Clamp;
    AddressV = Clamp;
};

texture mipmap_point_tex0 : fifarna < string name = "checker1.dds"; >;
sampler2D pointSampler0 : fifarna < string Texture = "mipmap_point_tex0"; string name = "checker1.dds"; > = sampler_state
{
    Texture = <mipmap_point_tex0>;
    MipFilter = Point;
    MinFilter = Point;
    MagFilter = Point;
    AddressU = Clamp;
    AddressV = Clamp;
};

float2 HalfTexelOffset : fifarna;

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

// next mip level from the one above
float4 ps_simple(VS_OUTPUT IN) : COLOR
{
    return tex2Dbias(sampler0, float4(IN.uv + HalfTexelOffset, 0.0f, -1.0f));
}

float4 ps_copy(VS_OUTPUT IN) : COLOR
{
    return tex2D(pointSampler0, IN.uv);
}

float4 ps_edge_boost(VS_OUTPUT IN) : COLOR
{
    return saturate(1.125f - 0.125f / tex2Dbias(sampler0, float4(IN.uv, 0.0f, -1.0f)));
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
        PixelShader = compile ps_2_0 ps_simple();
    }
}
technique copy
{
    pass P0
    {
        ZEnable = false;
        ZWriteEnable = false;
        CullMode = None;
        AlphaBlendEnable = false;
        VertexShader = compile vs_2_0 vs_main();
        PixelShader = compile ps_2_0 ps_copy();
    }
}
technique edge_boost
{
    pass P0
    {
        ZEnable = false;
        ZWriteEnable = false;
        CullMode = None;
        AlphaBlendEnable = false;
        VertexShader = compile vs_2_0 vs_main();
        PixelShader = compile ps_2_0 ps_edge_boost();
    }
}
