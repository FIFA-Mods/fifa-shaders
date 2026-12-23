// GouraudApt: untextured Apt (EA's Flash-based UI) shapes: one color from the shape's color transform.
// Original: EA FIFA, hand-written assembly (the original text survives in the debug info and is kept below as
// comments); translated to HLSL here with the original profiles.
// Verified with tools\verify.py (translations): VS same outputs (checked symbolically), PS same code.
//
// Names: the assembly originals have no names; ours follow the later games' versions of these shaders or are
// descriptive. Struct type names are ours.

#Technique "default"
#VertexShader GouraudApt vs_1_1
// Original assembly (recovered from the debug info):
//     vs.1.1
//     dcl_position v0
//     m4x4 oPos, v0, c0
//     mov r0, c4
//     mul r0, c6, r0
//     add oD0, r0, c5.xyz
float4x4 MVPMatrix : register(c0);
float4 ColorMultiply : register(c4);   // color transform: multiply
float4 ColorAdd : register(c5);        // color transform: add
float4 ColorTint : register(c6);       // multiplied with ColorMultiply

struct VS_OUTPUT
{
    float4 Pos   : POSITION;
    float4 Color : COLOR0;
};

VS_OUTPUT GouraudApt(float4 Position : POSITION)
{
    VS_OUTPUT Out;
    Out.Pos = mul(Position, MVPMatrix);
    Out.Color = ColorTint * ColorMultiply + ColorAdd.xyzz;   // as in the original: the alpha gets ColorAdd.z
    return Out;
}
#End
#PixelShader GouraudApt ps_1_1
// Original assembly (recovered from the debug info):
//     ps.1.1
//     mov r0, v0
float4 GouraudApt(float4 Color : COLOR0) : COLOR0
{
    return Color;
}
#End
#End
