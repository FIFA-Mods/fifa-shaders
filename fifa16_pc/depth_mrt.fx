// depth_mrt.fx
// build: tools/fxtool.py build (D3DCompiler_46) - output is byte-identical to the FIFA 16 .fxo

string MatrixOrder = "gl";

float4x4 Projection : PROJECTION;
float4 Color : fifarna;

Texture2D texture0;

SamplerState sampler0 = sampler_state
{
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = Point;
    AddressU = Clamp;
    AddressV = Clamp;
};

struct VS_INPUT
{
    float2 position : POSITION0;
    float2 uv : TEXCOORD0;
};

struct VS_OUTPUT
{
    float2 uv : TEXCOORD0;
    float4 position : SV_POSITION;
};

VS_OUTPUT vs_main(VS_INPUT IN)
{
    VS_OUTPUT OUT;
    OUT.uv = IN.uv;
    OUT.position = mul(float4(IN.position, 0.0f, 1.0f), Projection);
    return OUT;
}

// spreads the depth values near 1, where most of them are
float4 ps_main(VS_OUTPUT IN) : SV_TARGET
{
    return pow(abs(texture0.Sample(sampler0, IN.uv).x), 35.0f);
}

technique Debug
{
    pass P0
    {
        AlphaBlendEnable = false;
        ZEnable = false;
        ZWriteEnable = false;
        CullMode = None;
        VertexShader = compile vs_5_0 vs_main();
        PixelShader = compile ps_5_0 ps_main();
    }
}
