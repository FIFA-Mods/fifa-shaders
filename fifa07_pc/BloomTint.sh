// BloomTint: bloom, last pass: the blurred bloom texture tinted with the vertex color, scaled by the vertex alpha,
// plus a constant color.
// Original: EA FIFA (eaglrm.o), Direct3D 8 assembly (the text is not stored; its disassembly is kept below as
// comments); translated to HLSL here with the original profiles.
// Verified with tools\verify.py (translations): all 3 programs are equivalent: 1 same code, 1 same outputs (checked
// symbolically), 1 same instructions apart from order, operand order or matrix macros.
//
// Techniques (the names are ours) and their implementations; the engine takes the first one the graphics card supports:
//   0 default   1: vertex and pixel shader; 2: vertex shader, fixed-function pixels
// The complete states of all implementations are in shaders_full.
//
// Names: the originals have no names; ours follow the later games' versions of these shaders or are descriptive.
// Struct type names are ours.

#Source "VS"
// Original assembly, default (disassembled):
//     vs_1_1
//     mov oPos, v0
//     mov oT0, v2
//     mov oD0, v1
struct VS_INPUT
{
    float4 Position   : POSITION;
    float4 Color      : COLOR0;
    float4 TextureUV0 : TEXCOORD0;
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

#Source "VS_MATRIX"
// Original assembly, default_2 (disassembled):
//     vs_1_1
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
    float4 TextureUV0 : TEXCOORD0;
    float4 Color      : COLOR0;
};

VS_OUTPUT BloomTint(VS_INPUT i)
{
    VS_OUTPUT Out;
    Out.Pos = mul(i.Position, MVPMatrix);
    Out.TextureUV0 = i.TextureUV0;
    Out.Color = i.Color;
    return Out;
}
#End

#Source "PS"
// Original assembly, default (disassembled):
//     ps_1_1
//     tex t0
//     mul r0.xyz, t0, v0
//     + mov r0.w, v0.w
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

#Technique "default"
#VertexShader BloomTint vs_1_1 source=VS
#End
#PixelShader BloomTint ps_1_1 source=PS
#End
#End

#Technique "default_2"
#VertexShader BloomTint vs_1_1 source=VS_MATRIX
#End
// pixels: fixed function
//   stage 0: color MODULATE(TEXTURE, DIFFUSE), alpha MODULATE(TEXTURE, DIFFUSE)
#End
