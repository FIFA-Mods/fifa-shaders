// TextureApt: textured Apt (EA's Flash-based UI) shapes: the texture through the shape's color transform (multiply,
// then add).
// Original: EA FIFA, hand-written assembly (the text is not stored; its disassembly is kept below as comments, with a
// blank line where the original has other lines in between); translated to HLSL here with the original profiles.
// Verified with tools\verify.py (translations): VS same outputs (checked symbolically), PS equivalent (operand order /
// co-issue).
//
// Names: the assembly originals have no names; ours are descriptive (MVPMatrix as in the engine's render-method
// tables).

#Technique "default"
#VertexShader TextureApt vs_1_1
// Original assembly (disassembled; the text is not stored):
//     vs_1_1
//     dcl_position v0
//     m4x4 oPos, v0, c0
//
//     dp4 oT0.x, v0, c7
//     dp4 oT0.y, v0, c8
//
//     mov r0, c4
//     mul oD0, c6, r0
//     mov oD1, c5
//     slt oD1.w, r0.w, r0.w
float4x4 MVPMatrix : register(c0);
float4 ColorMultiply : register(c4);   // color transform: multiply
float4 ColorAdd : register(c5);        // color transform: add
float4 ColorTint : register(c6);       // multiplied with ColorMultiply
float4 TexMatrix[2] : register(c7);    // texture coordinates from the position

struct VS_OUTPUT
{
    float4 Pos       : POSITION;
    float2 TexCoord0 : TEXCOORD0;
    float4 Color0    : COLOR0;
    float4 Color1    : COLOR1;
};

VS_OUTPUT TextureApt(float4 Position : POSITION)
{
    VS_OUTPUT Out;
    Out.Pos = mul(Position, MVPMatrix);
    Out.TexCoord0 = float2(dot(Position, TexMatrix[0]), dot(Position, TexMatrix[1]));
    Out.Color0 = ColorTint * ColorMultiply;
    Out.Color1 = float4(ColorAdd.xyz, 0);
    return Out;
}
#End
#PixelShader TextureApt ps_1_1
// Original assembly (disassembled; the text is not stored):
//     ps_1_1
//     tex t0
//     mad r0, v0, t0, v1
sampler2D TextureAptSampler : register(s0);

float4 TextureApt(float4 Color0 : COLOR0, float4 Color1 : COLOR1, float2 TexCoord0 : TEXCOORD0) : COLOR0
{
    return Color0 * tex2D(TextureAptSampler, TexCoord0) + Color1;
}
#End
#End
