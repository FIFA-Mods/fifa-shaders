// missingShader.fx
// build: tools/fxtool.py build (D3DCompiler_46) - output is byte-identical to the FIFA 16 .fxo

string MatrixOrder = "gl";

float4x4 WorldViewProjection : WorldViewProjection;

Texture2D texture0;

SamplerState sampler0 = sampler_state
{
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = Linear;
    AddressU = Wrap;
    AddressV = Wrap;
};

struct VS_INPUT
{
    float3 position : POSITION0;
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
    OUT.position = mul(float4(IN.position, 1.0f), WorldViewProjection);
    return OUT;
}

float4 ps_main(VS_OUTPUT IN) : SV_Target
{
    return texture0.Sample(sampler0, IN.uv);
}

technique tec0
{
    pass P0
    {
        VertexShader = compile vs_4_0 vs_main();
        PixelShader = compile ps_4_0 ps_main();
    }
}
