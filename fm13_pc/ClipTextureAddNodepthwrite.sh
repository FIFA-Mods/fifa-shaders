// ClipTextureAddNodepthwrite: additive textured geometry modulated by the vertex color (color doubled), no depth
// writes.
// Original: EA FIFA, hand-written assembly (the original text survives in the debug info and is kept below as
// comments); translated to HLSL here with the original profiles.
// Verified with tools\verify.py (translations): VS same instructions, reordered, PS equivalent (operand order /
// co-issue).
//
// Names: the assembly originals have no names; ours follow the other shaders (<shader>Sampler, Color, TextureUV0) and
// the engine's constant names (MVPMatrix, from GfxCore's render-method tables).

#Technique "default"
#VertexShader ClipTextureAddNodepthwrite vs_1_1
// Original assembly (recovered from the debug info):
//     vs.1.1
//     dcl_position v0
//     dcl_color v1
//     dcl_texcoord0 v2
//
//     m4x4 oPos, v0, c0
//     mov oT0, v2
//     mov oD0, v1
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

VS_OUTPUT ClipTextureAddNodepthwrite(VS_INPUT i)
{
    VS_OUTPUT Out;
    Out.Pos = mul(i.Position, MVPMatrix);
    Out.Color = i.Color;
    Out.TextureUV0 = i.TextureUV0;
    return Out;
}
#End
#PixelShader ClipTextureAddNodepthwrite ps_1_1
// Original assembly (recovered from the debug info):
//     ps.1.1
//
//     tex t0
//
//     // result goes in output color
//     mul_x2 r0.rgb, v0, t0
//     mul r0.a, v0, t0
sampler2D ClipTextureAddNodepthwriteSampler : register(s0);

float4 ClipTextureAddNodepthwrite(float4 Color : COLOR0, float4 TextureUV0 : TEXCOORD0) : COLOR0
{
    float4 texCol = tex2D(ClipTextureAddNodepthwriteSampler, TextureUV0.xy);
    return float4(Color.rgb * texCol.rgb * 2, Color.a * texCol.a);
}
#End
#End
