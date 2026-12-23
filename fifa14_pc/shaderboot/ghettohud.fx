// ghettohud.fx
// build: fxc /T fx_2_0 /Op /Gec (9.29.952.3111) - output is byte-identical to the FIFA 14 .fxo

float4x4 Projection : PROJECTION;

struct VS_INPUT
{
    float4 position : POSITION;
    float4 color : COLOR0;
};

struct VS_OUTPUT
{
    float4 position : POSITION;
    float4 color : COLOR0;
};

VS_OUTPUT vs_main(VS_INPUT IN)
{
    VS_OUTPUT OUT;
    OUT.position = mul(float4(IN.position.xyz, 1.0f), Projection);
    OUT.color = IN.color;
    return OUT;
}

float4 ps_main(VS_OUTPUT IN) : COLOR
{
    return IN.color;
}

technique vertex
{
    pass P0
    {
        ZEnable = false;
        ZWriteEnable = false;
        CullMode = None;
        AlphaTestEnable = true;
        AlphaRef = 32;
        AlphaFunc = Greater;
        BlendOp = Add;
        SrcBlend = SrcAlpha;
        DestBlend = InvSrcAlpha;
        AlphaBlendEnable = true;
        BlendOpAlpha = Add;
        SrcBlendAlpha = One;
        DestBlendAlpha = One;
        SeparateAlphaBlendEnable = true;
        VertexShader = compile vs_2_0 vs_main();
        PixelShader = compile ps_2_0 ps_main();
    }
}
