// BloomTint: bloom, last pass: the blurred bloom texture tinted with the vertex color, scaled by the vertex alpha,
// plus a constant color.
// Original: EA FIFA, hand-written assembly (the original text survives in the debug info and is kept below as
// comments); translated to HLSL here with the original profiles.
// Verified with tools\verify.py (translations): VS same code, PS same outputs (checked symbolically).
//
// Names: the assembly originals have no names; ours follow the later games' versions of these shaders or are
// descriptive. Struct type names are ours.

#Technique "default"
#VertexShader BloomTint vs_1_1
// Original assembly (recovered from the debug info):
//     vs.1.1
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
// Original assembly (recovered from the debug info):
//     ps.1.1
//     tex t0
//
//     mul r0.rgb, t0, v0
//     + mov r0.a, v0.a        ; get alpha fron vertex.color.a
//
//     mul r0.rgb, r0, v0.a    ; blend
//     add r0.rgb, r0, c0      ; add TintAdditive
float4 BloomAdd : register(c0);
sampler2D BloomTintSampler : register(s0);

float4 BloomTint(float4 Color : COLOR0, float4 TextureUV0 : TEXCOORD0) : COLOR0
{
    float4 texCol = tex2D(BloomTintSampler, TextureUV0.xy);
    return float4(texCol.rgb * Color.rgb * Color.a + BloomAdd.rgb, Color.a);
}
#End
#End
