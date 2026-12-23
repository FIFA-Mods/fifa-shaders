// Gouraud_Skin: skinned mesh with plain vertex color.
// Original: EA FIFA. VS: HLSL, compiled with D3DX9_37 (HLSL Shader Compiler 9.22.949.2248).
// default PS: hand-written assembly (ps_1_1, mov r0, v0); translated to HLSL here, producing the same code.
// DepthOfField PS: HLSL (D3DX9_37).
// Verified with tools\verify.py: identical instructions, constants and debug names (default PS: same code).
//
// Techniques and macros (macro names are ours: the technique name in capitals):
//   default       -
//   DepthOfField  DEPTHOFFIELD  also writes depth (distance / 15000) to a second render target
// In vanilla FM13 the engine cannot reach the DepthOfField pixel shader (RECONSTRUCTION_PLAN.md 1.6), so that
// technique never runs. Loading this file brings it back.
//
// Names come from the original debug info, except: SkinPosition, SkinNormal (not stored), the struct type names
// VS_INPUT, VS_OUTPUT, PS_OUTPUT, and the default PS (the assembly original has no names).

#Source "VS"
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
#ifdef DEPTHOFFIELD
    float  Depth  : TEXCOORD7;
#endif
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

VS_OUTPUT Gouraud_Skin(VS_INPUT i)
{
    VS_OUTPUT Out;
    Out.Pos = mul(GpuSkinPosition(i.Position, i.BlendIndex, i.BlendWeights), MVPMatrix);
    Out.Color0 = i.Color;
#ifdef DEPTHOFFIELD
    Out.Depth = length(Out.Pos) / 15000.0;
#endif
    return Out;
}
#End

#Technique "default"
#VertexShader Gouraud_Skin vs_2_0 source=VS
#End
#PixelShader Gouraud_Skin ps_1_1
// Original assembly (disassembled; the text is not stored):
//     ps_1_1
//     mov r0, v0
float4 Gouraud_Skin(float4 Color0 : COLOR0) : COLOR0
{
    return Color0;
}
#End
#End

#Technique "DepthOfField"
#VertexShader Gouraud_Skin vs_2_0 source=VS DEPTHOFFIELD
#End
#PixelShader Gouraud_Skin ps_2_0
// The original reuses the vertex shader's output struct as the input; Pos is not read here.
struct VS_OUTPUT
{
    float4 Pos    : POSITION;
    float  Depth  : TEXCOORD7;
    float4 Color0 : COLOR0;
};

struct PS_OUTPUT
{
    float4 Color : COLOR0;
    float4 Depth : COLOR1;
};

PS_OUTPUT Gouraud_Skin(VS_OUTPUT i)
{
    PS_OUTPUT o;
    o.Color = i.Color0;
    o.Depth = float4(i.Depth, 0, 0, 1);
    return o;
}
#End
#End
