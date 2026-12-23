// debugcursor.fx
// build: tools/fxtool.py build (D3DCompiler_46) - output is byte-identical to the FIFA 16 .fxo

string MatrixOrder = "gl";

float4x4 Projection : PROJECTION;

Texture2D texture0;

SamplerState sampler0 = sampler_state
{
    MinFilter = Point;
    MagFilter = Point;
    MipFilter = Point;
    AddressU = Clamp;
    AddressV = Clamp;
};

struct VS_INPUT
{
    float2 position : POSITION0;
    float2 uv : TEXCOORD0;
    float4 color : COLOR0;
};

struct VS_OUTPUT
{
    float2 uv : TEXCOORD0;
    float4 color : COLOR0;
    float4 position : SV_POSITION;
};

VS_OUTPUT vs_main(VS_INPUT IN)
{
    VS_OUTPUT OUT;
    OUT.uv = IN.uv;
    OUT.color = IN.color;
    OUT.position = mul(float4(IN.position, 0.0f, 1.0f), Projection);
    return OUT;
}

float4 ps_main(VS_OUTPUT IN) : SV_Target
{
    return texture0.Sample(sampler0, IN.uv) * IN.color;
}

technique debugcursor
{
    pass P0
    {
        AlphaBlendEnable = true;
        SrcBlend = One;
        DestBlend = Zero;
        ZEnable = false;
        ZWriteEnable = false;
        CullMode = None;
        VertexShader = compile vs_4_0 vs_main();
        PixelShader = compile ps_4_0 ps_main();
    }
}
