// ClipTextureAlphablend: alpha-blended textured geometry modulated by the vertex color (color doubled).
// Original: EA FIFA. default VS, default PS, RenderZ VS: hand-written assembly (the text is not stored; its disassembly
// is kept below as comments, with a blank line where the original has other lines in between); translated to HLSL here
// with the original profiles.
// RenderZ PS: HLSL, compiled with D3DX9_37 (HLSL Shader Compiler 9.22.949.2248).
// Verified with tools\verify.py: RenderZ PS identical instructions, constants and debug names. Translations: default VS
// equivalent (matrix macros expanded), default PS equivalent (operand order / co-issue), RenderZ VS same instructions,
// reordered.
//
// Techniques and macros (macro names are ours: the technique name in capitals):
//   default  -
//   RenderZ  RENDERZ  also passes the clip-space position on; the pixel shader writes depth
//                     (distance / 15000) to a second render target
// In vanilla FM13 only "default" runs: the engine cannot reach the RenderZ pixel shader (RECONSTRUCTION_PLAN.md 1.6).
// Loading this file brings that technique back.
//
// Names: the assembly originals have no names; ours follow the RenderZ pixel shader's debug info
// (ClipTextureAlphablendSampler, Color, TextureUV0, Position, o) and the engine's constant names (MVPMatrix, from
// GfxCore's render-method tables). Struct type names are ours.

#Source "VS"
// Original assembly, default technique (disassembled; the text is not stored):
//     vs_1_1
//     dcl_position v0
//     dcl_texcoord v1
//     dcl_color v2
//
//     m4x4 oPos, v0, c0
//     mov oT0, v1
//     mov oD0, v2
// Original assembly, RenderZ technique (disassembled; the text is not stored):
//     vs_1_1
//     dcl_position v0
//     dcl_texcoord v1
//     dcl_color v2
//
//     m4x4 r0, v0, c0
//     mov oPos, r0
//     mov oT0, v1
//     mov oD0, v2
//     mov oT7, r0
float4x4 MVPMatrix : register(c0);

struct VS_INPUT
{
    float4 Position   : POSITION;
    float4 TextureUV0 : TEXCOORD0;
    float4 Color      : COLOR0;
};

struct VS_OUTPUT
{
    float4 Pos        : POSITION;
    float4 TextureUV0 : TEXCOORD0;
    float4 Color      : COLOR0;
#ifdef RENDERZ
    float4 Position   : TEXCOORD7;
#endif
};

VS_OUTPUT ClipTextureAlphablend(VS_INPUT i)
{
    VS_OUTPUT Out;
    Out.Pos = mul(i.Position, MVPMatrix);
    Out.TextureUV0 = i.TextureUV0;
    Out.Color = i.Color;
#ifdef RENDERZ
    Out.Position = Out.Pos;
#endif
    return Out;
}
#End

#Technique "default"
#VertexShader ClipTextureAlphablend vs_1_1 source=VS
#End
#PixelShader ClipTextureAlphablend ps_1_1
// Original assembly (disassembled; the text is not stored):
//     ps_1_1
//     tex t0
//
//     mul_x2 r0.xyz, v0, t0
//     mul r0.w, v0, t0
sampler2D ClipTextureAlphablendSampler : register(s0);

float4 ClipTextureAlphablend(float4 Color : COLOR0, float4 TextureUV0 : TEXCOORD0) : COLOR0
{
    float4 texCol = tex2D(ClipTextureAlphablendSampler, TextureUV0.xy);
    return float4(Color.rgb * texCol.rgb * 2, Color.a * texCol.a);
}
#End
#End

#Technique "RenderZ"
#VertexShader ClipTextureAlphablend vs_1_1 source=VS RENDERZ
#End
#PixelShader ClipTextureAlphablend ps_2_0
sampler2D ClipTextureAlphablendSampler : register(s0);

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

PS_OUTPUT ClipTextureAlphablend(PS_INPUT i)
{
    PS_OUTPUT o;
    o.Color = tex2D(ClipTextureAlphablendSampler, i.TextureUV0.xy) * i.Color * 2;
    o.Depth = float4(length(i.Position) / 15000.0, 0, 0, 1);
    return o;
}
#End
#End
