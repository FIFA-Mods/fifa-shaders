// BloomTint: bloom, last pass: the blurred bloom texture tinted with the vertex color, scaled by the vertex alpha, plus
// a constant color.
// Original: EA FIFA, hand-written assembly (the text is not stored; its disassembly is kept below as comments, with a
// blank line where the original has other lines in between); translated to HLSL here with the original profiles.
// Verified with tools\verify.py (translations): VS same code, PS same outputs (checked symbolically).
//
// Names: the assembly originals have no names; ours are descriptive. Struct type names are ours.

#Technique "default"
#VertexShader BloomTint vs_1_1
// Original assembly (disassembled; the text is not stored):
//     vs_1_1
//     dcl_position v0
//     dcl_texcoord v1
//     dcl_color v2
//
//     mov oPos, v0
//     mov oT0, v1
//     mov oD0, v2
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
};

// The positions are already in clip space.
VS_OUTPUT BloomTint(VS_INPUT i)
{
    VS_OUTPUT Out;
    Out.Pos = i.Position;
    Out.TextureUV0 = i.TextureUV0;
    Out.Color = i.Color;
    return Out;
}
#End
#PixelShader BloomTint ps_1_1
// Original assembly (disassembled; the text is not stored):
//     ps_1_1
//     tex t0
//
//     mul r0.xyz, t0, v0
//     + mov r0.w, v0.w
//
//     mul r0.xyz, r0, v0.w
//     add r0.xyz, r0, c0
float4 BloomAdd : register(c0);
sampler2D BloomTintSampler : register(s0);

float4 BloomTint(float4 Color : COLOR0, float4 TextureUV0 : TEXCOORD0) : COLOR0
{
    float4 texCol = tex2D(BloomTintSampler, TextureUV0.xy);
    return float4(texCol.rgb * Color.rgb * Color.a + BloomAdd.rgb, Color.a);
}
#End
#End
