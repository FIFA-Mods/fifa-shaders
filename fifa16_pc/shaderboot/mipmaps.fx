// mipmaps.fx
// build: tools/fxtool.py build (D3DCompiler_46) - output is byte-identical to the FIFA 16 .fxo

Texture2DArray mipmap_tex0;

SamplerState sampler0 = sampler_state
{
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = Point;
    AddressU = Clamp;
    AddressV = Clamp;
};

Texture2D mipmap_point_tex0;

SamplerState pointSampler0 = sampler_state
{
    MinFilter = Point;
    MagFilter = Point;
    MipFilter = Point;
    AddressU = Clamp;
    AddressV = Clamp;
};

float2 HalfTexelOffset : fifarna = { 0.0f, 0.0f };

struct VS_INPUT
{
    float2 position : POSITION0;
    float2 uv : TEXCOORD0;
};

struct VS_OUTPUT
{
    float2 uv : TEXCOORD0;
    float4 position : SV_Position;
};

VS_OUTPUT vs_main(VS_INPUT IN)
{
    VS_OUTPUT OUT;
    OUT.uv = IN.uv;
    OUT.position = float4(IN.position, 0.0f, 1.0f);
    return OUT;
}

float4 ps_simple(VS_OUTPUT IN) : SV_Target
{
    return mipmap_tex0.Sample(sampler0, float3(IN.uv + HalfTexelOffset, 0.0f));
}

float4 ps_simple_array(VS_OUTPUT IN) : SV_Target
{
    return mipmap_tex0.Sample(sampler0, float3(IN.uv, 0.0f));
}

float4 ps_copy(VS_OUTPUT IN) : SV_Target
{
    return mipmap_point_tex0.Sample(pointSampler0, IN.uv);
}

float4 ps_edge_boost(VS_OUTPUT IN) : SV_Target
{
    return saturate(1.125f - 0.125f / mipmap_tex0.SampleBias(sampler0, float3(IN.uv, 0.0f), -1.0f));
}

technique simple
{
    pass P0
    {
        AlphaBlendEnable = false;
        ZEnable = false;
        ZWriteEnable = false;
        CullMode = None;
        VertexShader = compile vs_4_0 vs_main();
        PixelShader = compile ps_4_0 ps_simple();
    }
}

technique simple_array
{
    pass P0
    {
        AlphaBlendEnable = false;
        ZEnable = false;
        ZWriteEnable = false;
        CullMode = None;
        VertexShader = compile vs_4_0 vs_main();
        PixelShader = compile ps_4_0 ps_simple_array();
    }
}

technique copy
{
    pass P0
    {
        AlphaBlendEnable = false;
        ZEnable = false;
        ZWriteEnable = false;
        CullMode = None;
        VertexShader = compile vs_4_0 vs_main();
        PixelShader = compile ps_4_0 ps_copy();
    }
}

technique edge_boost
{
    pass P0
    {
        AlphaBlendEnable = false;
        ZEnable = false;
        ZWriteEnable = false;
        CullMode = None;
        VertexShader = compile vs_4_0 vs_main();
        PixelShader = compile ps_4_0 ps_edge_boost();
    }
}
