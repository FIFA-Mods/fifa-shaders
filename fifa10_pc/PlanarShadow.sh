// PlanarShadow: projected shadow of static geometry, flat color with a height-based alpha fade. Unlike FIFA 09, the
// color also fades to white with the alpha (as needed for multiplying it onto the picture).
// Original: EA FIFA, HLSL, compiled with D3DX9_37 (HLSL Shader Compiler 9.22.949.2248).
// Verified with tools\verify.py: identical instructions, constants and debug names.
#Technique "default"
#VertexShader PlanarShadow vs_2_0
float4x4 MVPMatrix : register(c0);
float4 IrradBlock[3] : register(c16);

struct VS_INPUT
{
    float3 Position : POSITION;
    float4 Color0   : COLOR0;
};

struct VS_OUTPUT
{
    float4 Pos    : POSITION;
    float4 Color0 : COLOR0;
};

VS_OUTPUT PlanarShadow(VS_INPUT i)
{
    VS_OUTPUT Out;
    float temp = i.Position.y * IrradBlock[1].z;
    temp = min(temp, IrradBlock[2].y);
    Out.Color0.w = IrradBlock[1].x + IrradBlock[1].y * temp;
    Out.Color0.xyz = IrradBlock[0].xyz * Out.Color0.w + (1 - Out.Color0.w);   // the color fades to white
    Out.Pos = mul(float4(i.Position, 1.0), MVPMatrix);
    return Out;
}
#End
#PixelShader PlanarShadow ps_2_0
struct PS_INPUT
{
    float4 Col0 : COLOR0;
};

struct PS_OUTPUT
{
    float4 Color : COLOR0;
};

PS_OUTPUT PlanarShadow(PS_INPUT i)
{
    PS_OUTPUT Out;
    Out.Color = i.Col0;
    return Out;
}
#End
#End
