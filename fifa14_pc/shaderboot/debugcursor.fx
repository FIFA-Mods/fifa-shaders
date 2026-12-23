// debugcursor.fx
// build: fxc /T fx_2_0 /Op /Gec (9.29.952.3111) - output is byte-identical to the FIFA 14 .fxo

float4x4 Projection : PROJECTION;

texture texture0 : fifarna < string name = "checker1.dds"; >;
sampler2D sampler0 : fifarna < string Texture = "texture0"; string name = "checker1.dds"; > = sampler_state
{
    Texture = <texture0>;
    MipFilter = Point;
    MinFilter = Point;
    MagFilter = Point;
    AddressU = Clamp;
    AddressV = Clamp;
};

struct VS_INPUT
{
    float4 position : POSITION;
    float4 uv : TEXCOORD0;
    float4 color : COLOR0;
};

struct VS_OUTPUT
{
    float4 position : POSITION;
    float2 uv : TEXCOORD0;
    float4 color : COLOR0;
};

VS_OUTPUT vs_main(VS_INPUT IN)
{
    VS_OUTPUT OUT;
    OUT.position = mul(float4(IN.position.xy, 0.0f, 1.0f), Projection);
    OUT.uv = IN.uv.xy;
    OUT.color = IN.color;
    return OUT;
}

float4 ps_main(VS_OUTPUT IN) : COLOR
{
    return tex2D(sampler0, IN.uv) * IN.color;
}

technique debugcursor
{
    pass P0
    {
        ZEnable = false;
        ZWriteEnable = false;
        CullMode = None;
        AlphaBlendEnable = true;
        VertexShader = compile vs_3_0 vs_main();
        PixelShader = compile ps_3_0 ps_main();
    }
}
