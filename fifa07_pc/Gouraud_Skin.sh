// Gouraud_Skin: player geometry with plain vertex color (color doubled). The vertices are already skinned.
// Original: EA FIFA (eaglrm.o), Direct3D 8 assembly (the text is not stored; its disassembly is kept below as
// comments); translated to HLSL here with the original profiles.
// Verified with tools\verify.py (translations): all 6 programs: same outputs (checked symbolically).
//
// Techniques (the names are ours) and their implementations; the engine takes the first one the graphics card supports:
//   0 default   1: vertex and pixel shader; 2-3: fixed function only
//   1 fog       1: vertex and pixel shader; 2-3: fixed function only
//   2 simple    1: vertex and pixel shader; 2-3: fixed function only
// FIFA 07 selects fog while SGR::Fog is on, else default; simple for objects created while a certain global flag is
// set.
// The complete states of all implementations are in shaders_full.
//
// Names: the originals have no names; ours follow the later games' versions of these shaders or are descriptive.
// Struct type names are ours.

#Source "VS"
// Original assembly, default, fog, simple (disassembled):
//     vs_1_1
//     mov a0.x, c34.x
//     dp4 oPos.x, v0, c0
//     dp4 oPos.y, v0, c1
//     dp4 oPos.z, v0, c2
//     dp4 oPos.w, v0, c3
//     mov oD0, v3
float4x4 MVPMatrix : register(c0);

struct VS_INPUT
{
    float4 Position   : POSITION;
    float4 Color      : COLOR0;
};

struct VS_OUTPUT
{
    float4 Pos        : POSITION;
    float4 Color      : COLOR0;
};

// The assembly also loads the address register a0 from a constant and never uses it; HLSL cannot express that.
VS_OUTPUT Gouraud_Skin(VS_INPUT i)
{
    VS_OUTPUT Out;
    Out.Pos = mul(i.Position, MVPMatrix);
    Out.Color = i.Color;
    return Out;
}
#End

#Source "PS"
// Original assembly, default, fog, simple (disassembled):
//     ps_1_1
//     mov_x2 r0.xyz, v0
//     mov r0.w, v0
float4 Gouraud_Skin(float4 Color : COLOR0) : COLOR0
{
    return float4(Color.rgb * 2, Color.a);
}
#End

#Technique "default"
#VertexShader Gouraud_Skin vs_1_1 source=VS
#End
#PixelShader Gouraud_Skin ps_1_1 source=PS
#End
#End

#Technique "fog"
#VertexShader Gouraud_Skin vs_1_1 source=VS
#End
#PixelShader Gouraud_Skin ps_1_1 source=PS
#End
#End

#Technique "simple"
#VertexShader Gouraud_Skin vs_1_1 source=VS
#End
#PixelShader Gouraud_Skin ps_1_1 source=PS
#End
#End
