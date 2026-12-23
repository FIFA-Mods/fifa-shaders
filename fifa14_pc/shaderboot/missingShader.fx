// missingShader.fx
// build: fxc /T fx_2_0 /Op /Gec (9.29.952.3111) - output is byte-identical to the FIFA 14 .fxo

float4x4 WorldViewProjection : WorldViewProjection;

texture texture0 : textures < string name = "checker1.dds"; >;
sampler2D sampler0 : textures < string Texture = "texture0"; string name = "checker1.dds"; > = sampler_state
{
    Texture = <texture0>;
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = Linear;
    AddressU = Wrap;
    AddressV = Wrap;
};

struct VS_INPUT
{
    float4 position : POSITION;
    float4 uv : TEXCOORD0;
    float4 uv1 : TEXCOORD1;
};

struct VS_OUTPUT
{
    float4 position : POSITION;
    float2 uv : TEXCOORD0;
    float2 uv1 : TEXCOORD1;
};

VS_OUTPUT vs_main(VS_INPUT IN)
{
    VS_OUTPUT OUT;
    OUT.position = mul(float4(IN.position.xyz, 1.0f), WorldViewProjection);
    OUT.uv = IN.uv.xy;
    OUT.uv1 = IN.uv1.xy;
    return OUT;
}

float4 ps_main(VS_OUTPUT IN) : COLOR
{
    return tex2D(sampler0, IN.uv);
}

technique tec0
{
    pass P0
    {
        VertexShader = compile vs_3_0 vs_main();
        PixelShader = compile ps_3_0 ps_main();
    }
}
