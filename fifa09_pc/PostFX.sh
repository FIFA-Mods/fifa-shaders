// PostFX: full-screen color transform: a color matrix (three weighted mixes of the screen color, each contributing its
// own color) plus an offset.
// Original: EA FIFA, hand-written assembly (the text is not stored; its disassembly is kept below as comments, with a
// blank line where the original has other lines in between); translated to HLSL here with the original profiles.
// Verified with tools\verify.py (translations): VS equivalent (matrix macros expanded), PS same outputs (checked
// symbolically).
//
// Names: the assembly originals have no names; ours are descriptive. Struct type names are ours.

#Technique "default"
#VertexShader PostFX vs_1_1
// Original assembly (disassembled; the text is not stored):
//     vs_1_1
//     dcl_position v0
//     dcl_texcoord v1
//     dcl_color v2
//
//     m4x4 oPos, v0, c0
//     mov oT0, v1
//     mov oD0, v2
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
};

VS_OUTPUT PostFX(VS_INPUT i)
{
    VS_OUTPUT Out;
    Out.Pos = mul(i.Position, MVPMatrix);
    Out.TextureUV0 = i.TextureUV0;
    Out.Color = i.Color;
    return Out;
}
#End
#PixelShader PostFX ps_1_1
// Original assembly (disassembled; the text is not stored):
//     ps_1_1
//     tex t0
//     dp3 r0, t0, c0
//     dp3 r1, t0, c1
//     dp3 t1, t0, c2
//     mul t1, t1, c6
//     mad r0, r0, c4, t1
//     mad r0, r1, c5, r0
//     add_x4 r0, r0, c3
float4 ColorMix[3] : register(c0);   // c0-c2: weights of three mixes of the texture's rgb
float4 ColorOffset : register(c3);
float4 MixColor[3] : register(c4);   // c4-c6: the color each mix contributes
sampler2D PostFXSampler : register(s0);

// ps_1_1 constants must lie in [-1, 1], hence the final * 4: the constants hold a quarter of the real values.
float4 PostFX(float4 TextureUV0 : TEXCOORD0) : COLOR0
{
    float3 texCol = tex2D(PostFXSampler, TextureUV0.xy).rgb;
    float4 result = dot(texCol, ColorMix[0].rgb) * MixColor[0]
                  + dot(texCol, ColorMix[1].rgb) * MixColor[1]
                  + dot(texCol, ColorMix[2].rgb) * MixColor[2];
    return (result + ColorOffset) * 4;
}
#End
#End
