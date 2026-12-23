// GouraudApt: untextured Apt (EA's Flash-based UI) shapes: one color from the shape's color transform.
// Original: EA FIFA (eaglrm.o), Direct3D 8 assembly (the text is not stored; its disassembly is kept below as
// comments); translated to HLSL here with the original profiles.
// Verified with tools\verify.py (translations): all 3 programs are equivalent: 2 same outputs (checked symbolically),
// 1 same code.
//
// Techniques (the names are ours) and their implementations; the engine takes the first one the graphics card supports:
//   0 default   1: vertex and pixel shader; 2: vertex shader, fixed-function pixels
// The complete states of all implementations are in shaders_full.
//
// Names: the originals have no names; ours follow the later games' versions of these shaders or are descriptive.
// Struct type names are ours.

#Source "VS"
// Original assembly, default, default_2 (disassembled):
//     vs_1_1
//     m4x4 oPos, v0, c0
//     mov r0, c4
//     mul r0, c6, r0
//     add oD0, r0, c5.xyzz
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

#Source "PS"
// Original assembly, default (disassembled):
//     ps_1_1
//     mov r0, v0
float4 GouraudApt(float4 Color : COLOR0) : COLOR0
{
    return Color;
}
#End

#Technique "default"
#VertexShader GouraudApt vs_1_1 source=VS
#End
#PixelShader GouraudApt ps_1_1 source=PS
#End
#End

#Technique "default_2"
#VertexShader GouraudApt vs_1_1 source=VS
#End
// pixels: fixed function
//   stage 0: color SELECTARG2(DIFFUSE), alpha SELECTARG2(DIFFUSE)
#End
