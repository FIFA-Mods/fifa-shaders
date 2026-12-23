// PlayerIDShader: draws a skinned player in a flat ID color (c11), e.g. for picking players under the mouse.
// Original: FM09 (Bright Future). VS: HLSL, compiled with D3DX9_37 (HLSL Shader Compiler 9.22.949.2248).
// PS: hand-written assembly (mov oC0, c11); translated to HLSL here, producing the same code.
// Verified with tools\verify.py: VS identical instructions, constants and debug names; PS same code.
//
// Names come from the original debug info, except: SkinPosition, SkinNormal (not stored), the struct type names
// VS_INPUT, VS_OUTPUT, and everything in the PS (the assembly original has no names; IDColor is ours).
#Technique "default"
#VertexShader PlayerIDShader vs_2_0
float4x4 MVPMatrix : register(c0);
float4 BlendMatrices[208] : register(c50);  // 3 rows (float3x4) per bone

struct VS_INPUT
{
    float3 Position     : POSITION;
    int4   BlendIndex   : BLENDINDICES;
    float3 BlendWeights : BLENDWEIGHT;
    float3 Normal       : NORMAL;
    float4 Color        : COLOR0;
};

struct VS_OUTPUT
{
    float4 Pos    : POSITION;
    float4 Color0 : COLOR0;
};

float4 SkinPosition(float3 position, int index)
{
    float4 worldPos;
    worldPos.x = dot(position, BlendMatrices[index * 3 + 0].xyz) + BlendMatrices[index * 3 + 0].w;
    worldPos.y = dot(position, BlendMatrices[index * 3 + 1].xyz) + BlendMatrices[index * 3 + 1].w;
    worldPos.z = dot(position, BlendMatrices[index * 3 + 2].xyz) + BlendMatrices[index * 3 + 2].w;
    worldPos.w = 1.0;
    return worldPos;
}

float3 SkinNormal(float3 normal, int index)
{
    float3 n;
    n.x = dot(normal, BlendMatrices[index * 3 + 0].xyz);
    n.y = dot(normal, BlendMatrices[index * 3 + 1].xyz);
    n.z = dot(normal, BlendMatrices[index * 3 + 2].xyz);
    return n;
}

float4 GpuSkinPosition(float3 position, int4 index, float3 weights)
{
    return SkinPosition(position, index.x) * weights.x
         + SkinPosition(position, index.y) * weights.y
         + SkinPosition(position, index.z) * weights.z;
}

// As in the original: all three terms use bone index.x, so normals follow only the first bone.
float3 GpuSkinNormal(float3 normal, int4 index, float3 weights)
{
    return SkinNormal(normal, index.x) * weights.x
         + SkinNormal(normal, index.x) * weights.y
         + SkinNormal(normal, index.x) * weights.z;
}

VS_OUTPUT PlayerIDShader(VS_INPUT i)
{
    VS_OUTPUT Out;
    Out.Pos = mul(GpuSkinPosition(i.Position, i.BlendIndex, i.BlendWeights), MVPMatrix);
    Out.Color0 = i.Color;
    return Out;
}
#End
#PixelShader PlayerIDShader ps_2_0
// Original assembly (disassembled; the text is not stored):
//     ps_2_0
//     mov oC0, c11
float4 IDColor : register(c11);

float4 PlayerIDShader() : COLOR0
{
    return IDColor;
}
#End
#End
