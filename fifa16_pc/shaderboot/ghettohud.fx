// ghettohud.fx
// build: tools/fxtool.py build (D3DCompiler_46) - output is byte-identical to the FIFA 16 .fxo

string MatrixOrder = "gl";

float4x4 Projection : PROJECTION;

struct VS_INPUT
{
    float3 position : POSITION0;
    float4 color : COLOR0;
};

struct VS_OUTPUT
{
    float4 color : COLOR0;
    float4 position : SV_POSITION;
};

VS_OUTPUT vs_main(VS_INPUT IN)
{
    VS_OUTPUT OUT;
    OUT.color = IN.color;
    OUT.position = mul(float4(IN.position, 1.0f), Projection);
    return OUT;
}

// dark or transparent pixels are left out
float4 ps_main(VS_OUTPUT IN) : SV_Target
{
    clip(IN.color - 32.0f / 255.0f);
    return IN.color;
}

technique vertex
{
    pass P0
    {
        AlphaBlendEnable = true;
        SrcBlend = SrcAlpha;
        DestBlend = InvSrcAlpha;
        SeparateAlphaBlendEnable = true;
        DestBlendAlpha = One;
        ZEnable = false;
        ZWriteEnable = false;
        CullMode = None;
        VertexShader = compile vs_4_0 vs_main();
        PixelShader = compile ps_4_0 ps_main();
    }
}
