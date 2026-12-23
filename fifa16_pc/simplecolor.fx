// simplecolor.fx
// build: tools/fxtool.py build (D3DCompiler_46) - output is byte-identical to the FIFA 16 .fxo

string MatrixOrder = "gl";

float4 dbg_color = { 1.0f, 1.0f, 1.0f, 1.0f };

struct PS_INPUT
{
    float3 normal : TEXCOORD0;
};

float4 ps_main(PS_INPUT IN) : SV_TARGET
{
    float3 light = saturate(dot(float3(-0.577f, 0.577f, -0.577f), IN.normal) * dbg_color.xyz);
    return float4(light * 0.2f + dbg_color.xyz * 0.05f, 1.0f);
}

technique basic
{
    pass P0
    {
        AlphaBlendEnable = false;
        ZEnable = true;
        ZWriteEnable = true;
        CullMode = CW;
        PixelShader = compile ps_5_0 ps_main();
    }
}
