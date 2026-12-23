// DATexture: textured geometry modulated by the vertex color.
// Original: EA FIFA, hand-written assembly (the original text survives in the debug info and is kept below as
// comments); translated to HLSL here with the original profiles.
// Verified with tools\verify.py (translations): VS equivalent (matrix macros expanded), PS same code.
//
// Names: the assembly originals have no names; ours follow the later games' versions of these shaders or are
// descriptive. Struct type names are ours.

#Technique "default"
#VertexShader DATexture vs_1_1
// Original assembly (recovered from the debug info):
//     vs.1.1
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

VS_OUTPUT DATexture(VS_INPUT i)
{
    VS_OUTPUT Out;
    Out.Pos = mul(i.Position, MVPMatrix);
    Out.Color = i.Color;
    Out.TextureUV0 = i.TextureUV0;
    return Out;
}
#End
#PixelShader DATexture ps_1_1
// Original assembly (recovered from the debug info):
//     ps.1.1
//     tex t0
//     mul r0, t0, v0
//     //mov r0, t0
sampler2D DATextureSampler : register(s0);

float4 DATexture(float4 Color : COLOR0, float4 TextureUV0 : TEXCOORD0) : COLOR0
{
    float4 texCol = tex2D(DATextureSampler, TextureUV0.xy);
    return texCol * Color;
}
#End
#End
