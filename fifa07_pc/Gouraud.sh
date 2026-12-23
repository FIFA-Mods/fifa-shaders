// Gouraud: untextured geometry with plain vertex color.
// Original: EA FIFA (eaglrm.o), Direct3D 8 assembly (the text is not stored; its disassembly is kept below as
// comments); translated to HLSL here with the original profiles.
// Verified with tools\verify.py (translations): all 2 programs are equivalent: 1 same instructions apart from order,
// operand order or matrix macros, 1 same code.
//
// Techniques (the names are ours) and their implementations; the engine takes the first one the graphics card supports:
//   0 default   1: vertex and pixel shader; 2: fixed function only
// The complete states of all implementations are in shaders_full.
//
// Names: the originals have no names; ours follow the later games' versions of these shaders or are descriptive.
// Struct type names are ours.

#Source "VS"
// Original assembly, default (disassembled):
//     vs_1_1
//     m4x4 oPos, v0, c0
//     mov oD0, v1
float4x4 MVPMatrix : register(c0);

struct VS_INPUT
{
    float4 Position : POSITION;
    float4 Color    : COLOR0;
};

struct VS_OUTPUT
{
    float4 Pos   : POSITION;
    float4 Color : COLOR0;
};

VS_OUTPUT Gouraud(VS_INPUT i)
{
    VS_OUTPUT Out;
    Out.Pos = mul(i.Position, MVPMatrix);
    Out.Color = i.Color;
    return Out;
}
#End

#Source "PS"
// Original assembly, default (disassembled):
//     ps_1_1
//     mov r0, v0
float4 Gouraud(float4 Color : COLOR0) : COLOR0
{
    return Color;
}
#End

#Technique "default"
#VertexShader Gouraud vs_1_1 source=VS
#End
#PixelShader Gouraud ps_1_1 source=PS
#End
#End
