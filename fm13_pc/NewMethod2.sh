// NewMethod2: textured geometry modulated by the vertex color (color doubled).
// Original: EA FIFA, hand-written assembly (the text is not stored; its disassembly is kept below as comments, with a
// blank line where the original has other lines in between); translated to HLSL here with the original profiles.
// Verified with tools\verify.py (translations): VS equivalent (matrix macros expanded), PS equivalent (operand order /
// co-issue).
//
// Names: the assembly originals have no names; ours follow the other shaders (<shader>Sampler, Color, TextureUV0) and
// the engine's constant names (MVPMatrix, from GfxCore's render-method tables).

#Technique "default"
#VertexShader NewMethod2 vs_1_1
// Original assembly (disassembled; the text is not stored):
//     vs_1_1
//     dcl_position v0
//     dcl_color v1
//     dcl_texcoord v2
//
//     m4x4 oPos, v0, c0
//     mov oD0, v1
//     mov oT0, v2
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
};

VS_OUTPUT NewMethod2(VS_INPUT i)
{
    VS_OUTPUT Out;
    Out.Pos = mul(i.Position, MVPMatrix);
    Out.Color = i.Color;
    Out.TextureUV0 = i.TextureUV0;
    return Out;
}
#End
#PixelShader NewMethod2 ps_1_1
// Original assembly (disassembled; the text is not stored):
//     ps_1_1
//     tex t0
//
//     mul_x2 r0.xyz, v0, t0
//     mul r0.w, v0, t0
sampler2D NewMethod2Sampler : register(s0);

float4 NewMethod2(float4 Color : COLOR0, float4 TextureUV0 : TEXCOORD0) : COLOR0
{
    float4 texCol = tex2D(NewMethod2Sampler, TextureUV0.xy);
    return float4(Color.rgb * texCol.rgb * 2, Color.a * texCol.a);
}
#End
#End
