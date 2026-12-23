// DATexture: textured geometry modulated by the vertex color.
// Original: EA FIFA. default VS, default PS, DepthOfField VS: hand-written assembly (the text is not stored; its
// disassembly is kept below as comments, with a blank line where the original has other lines in between); translated
// to HLSL here with the original profiles.
// DepthOfField PS: HLSL, compiled with D3DX9_37 (HLSL Shader Compiler 9.22.949.2248).
// Verified with tools\verify.py: DepthOfField PS identical instructions, constants and debug names. Translations:
// default VS equivalent (matrix macros expanded), default PS same code, DepthOfField VS same instructions, reordered.
//
// Techniques and macros (macro names are ours: the technique name in capitals):
//   default       -
//   DepthOfField  DEPTHOFFIELD  also passes the clip-space position on; the pixel shader writes depth
//                               (distance / 15000) to a second render target
// In vanilla FM13 only "default" runs: the engine cannot reach the DepthOfField pixel shader (RECONSTRUCTION_PLAN.md
// 1.6). Loading this file brings that technique back.
//
// Names: the assembly originals have no names; ours follow the DepthOfField pixel shader's debug info
// (DATextureSampler, Color, TextureUV0, Position, o) and the engine's constant names (MVPMatrix, from GfxCore's
// render-method tables). Struct type names are ours.

#Source "VS"
// Original assembly, default technique (disassembled; the text is not stored):
//     vs_1_1
//     dcl_position v0
//     dcl_color v1
//     dcl_texcoord v2
//
//     m4x4 oPos, v0, c0
//     mov oD0, v1
//     mov oT0, v2
// Original assembly, DepthOfField technique (disassembled; the text is not stored):
//     vs_1_1
//     dcl_position v0
//     dcl_color v1
//     dcl_texcoord v2
//
//     m4x4 r0, v0, c0
//     mov oPos, r0
//     mov oD0, v1
//     mov oT0, v2
//     mov oT7, r0
float4x4 MVPMatrix : register(c0);

struct VS_INPUT
{
    float4 Position   : POSITION;
    float4 Color      : COLOR0;
    float4 TextureUV0 : TEXCOORD0;
};

struct VS_OUTPUT
{
    float4 Pos        : POSITION;
    float4 Color      : COLOR0;
    float4 TextureUV0 : TEXCOORD0;
#ifdef DEPTHOFFIELD
    float4 Position   : TEXCOORD7;
#endif
};

VS_OUTPUT DATexture(VS_INPUT i)
{
    VS_OUTPUT Out;
    Out.Pos = mul(i.Position, MVPMatrix);
    Out.Color = i.Color;
    Out.TextureUV0 = i.TextureUV0;
#ifdef DEPTHOFFIELD
    Out.Position = Out.Pos;
#endif
    return Out;
}
#End

#Technique "default"
#VertexShader DATexture vs_1_1 source=VS
#End
#PixelShader DATexture ps_1_1
// Original assembly (disassembled; the text is not stored):
//     ps_1_1
//     tex t0
//     mul r0, t0, v0
sampler2D DATextureSampler : register(s0);

float4 DATexture(float4 Color : COLOR0, float4 TextureUV0 : TEXCOORD0) : COLOR0
{
    float4 texCol = tex2D(DATextureSampler, TextureUV0.xy);
    return texCol * Color;
}
#End
#End

#Technique "DepthOfField"
#VertexShader DATexture vs_1_1 source=VS DEPTHOFFIELD
#End
#PixelShader DATexture ps_2_0
sampler2D DATextureSampler : register(s0);

struct PS_INPUT
{
    float4 Color      : COLOR0;
    float4 TextureUV0 : TEXCOORD0;
    float3 Position   : TEXCOORD7;
};

struct PS_OUTPUT
{
    float4 Color : COLOR0;
    float4 Depth : COLOR1;
};

PS_OUTPUT DATexture(PS_INPUT i)
{
    PS_OUTPUT o;
    o.Color = tex2D(DATextureSampler, i.TextureUV0.xy) * i.Color;
    o.Depth = float4(length(i.Position) / 15000.0, 0, 0, 1);
    return o;
}
#End
#End
