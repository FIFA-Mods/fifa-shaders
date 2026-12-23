// PlanarShadow_Skin: projected shadow of a skinned mesh (one bone per vertex), flat color with a height-based alpha
// fade. Unlike FIFA 09, the color also fades to white with the alpha (as needed for multiplying it onto the picture).
// Original: EA FIFA, HLSL, compiled with D3DX9_37 (HLSL Shader Compiler 9.22.949.2248).
// Verified with tools\verify.py: identical instructions, constants and debug names.
//
// Names come from the original debug info, except the struct type names VS_INPUT, VS_OUTPUT, PS_INPUT, PS_OUTPUT
// (type names are not stored).
#Technique "default"
#VertexShader PlanarShadow_Skin vs_2_0
float4x4 MVPMatrix : register(c0);
float4 IrradBlock[3] : register(c16);       // [0].xyz = color; alpha = [1].x + [1].y * min(height * [1].z, [2].y)
float4 BlendMatrices[208] : register(c50);  // 3 rows (float3x4) per bone

struct VS_INPUT
{
    float3 Position   : POSITION;
    int4   BlendIndex : BLENDINDICES;
    float4 Color0     : COLOR0;
};

struct VS_OUTPUT
{
    float4 Pos    : POSITION;
    float4 Color0 : COLOR0;
};

VS_OUTPUT PlanarShadow_Skin(VS_INPUT i)
{
    VS_OUTPUT Out;
    int index = i.BlendIndex.x * 3;
    float4 blend;
    blend.x = dot(float4(i.Position, 1), BlendMatrices[index]);
    blend.y = dot(float4(i.Position, 1), BlendMatrices[index + 1]);
    blend.z = dot(float4(i.Position, 1), BlendMatrices[index + 2]);

    float temp = blend.y * IrradBlock[1].z;
    temp = min(temp, IrradBlock[2].y);
    Out.Color0.w = IrradBlock[1].x + IrradBlock[1].y * temp;
    Out.Color0.xyz = IrradBlock[0].xyz * Out.Color0.w + (1 - Out.Color0.w);   // the color fades to white
    Out.Pos = mul(float4(blend.xyz, 1), MVPMatrix);
    return Out;
}
#End
#PixelShader PlanarShadow_Skin ps_2_0
struct PS_INPUT
{
    float4 Col0 : COLOR0;
};

struct PS_OUTPUT
{
    float4 Color : COLOR0;
};

PS_OUTPUT PlanarShadow_Skin(PS_INPUT i)
{
    PS_OUTPUT Out;
    Out.Color = i.Col0;
    return Out;
}
#End
#End
