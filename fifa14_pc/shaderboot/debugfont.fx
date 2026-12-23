// debugfont.fx
// build: fxc /T fx_2_0 /Op /Gec (9.29.952.3111) - output is byte-identical to the FIFA 14 .fxo

float4x4 Projection : PROJECTION;
float4 ShadowData_X_Y_ColorMul : fifarna = { 0.0f, 0.0f, 1.0f, 0.0f };
float4 FontTextureOffset : fifarna;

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

// ShadowData_X_Y_ColorMul: xy = offset, z = colour factor
VS_OUTPUT vs_main(VS_INPUT IN)
{
    VS_OUTPUT OUT;
    // z > 0: the vertex is moved to the depth z without changing its place on the screen
    float4 pos = mul(float4(IN.position.xy + ShadowData_X_Y_ColorMul.xy, IN.position.z, 1.0f), Projection);
    float scale = IN.position.z / pos.w;
    if (pos.w != 0.0f && IN.position.z > 0.0f)
        pos = float4(pos.xy * scale, 0.0f, pos.w * scale);
    OUT.position = pos;
    OUT.uv = IN.uv.xy + FontTextureOffset.xy;
    OUT.color = float4(ShadowData_X_Y_ColorMul.zzz, 1.0f) * IN.color;
    return OUT;
}

float4 ps_main(VS_OUTPUT IN) : COLOR
{
    return tex2D(sampler0, IN.uv).x * IN.color;
}

technique debugfont
{
    pass P0
    {
        ZEnable = false;
        ZWriteEnable = false;
        CullMode = None;
        VertexShader = compile vs_2_0 vs_main();
        PixelShader = compile ps_2_0 ps_main();
    }
}
