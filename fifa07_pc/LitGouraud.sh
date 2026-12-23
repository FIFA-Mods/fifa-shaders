// LitGouraud: untextured geometry lit per vertex by three directional lights and ambient light.
// Original: EA FIFA (eaglrm.o), Direct3D 8 assembly (the text is not stored; its disassembly is kept below as
// comments); translated to HLSL here with the original profiles.
// Verified with tools\verify.py (translations): all 2 programs are equivalent: 1 same outputs (checked symbolically),
// 1 same code.
//
// Techniques (the names are ours) and their implementations; the engine takes the first one the graphics card supports:
//   0 default   1: vertex and pixel shader; 2: fixed function only
// The complete states of all implementations are in shaders_full.
//
// In the later games this shader is an unused placeholder; here it is a working one.
//
// Names: the originals have no names; ours follow the later games' versions of these shaders or are descriptive.
// Struct type names are ours.

#Source "VS"
// Original assembly, default (disassembled):
//     vs_1_1
//     mov a0.x, c23.x
//     dp3 r0.x, v1, c4
//     dp3 r0.y, v1, c5
//     dp3 r0.z, v1, c6
//     dp3 r0.w, r0, r0
//     rsq r0.w, r0.w
//     dp4 oPos.x, v0, c0
//     dp4 oPos.y, v0, c1
//     mul r0, r0, r0.w
//     mul r3, r0.x, c16[a0.x]
//     mad r4, r0.y, c17[a0.x], r3
//     mad r1, r0.z, c18[a0.x], r4
//     dp4 oPos.z, v0, c2
//     max r1, r1, c23.x
//     mul r5, c19[a0.x], r1.x
//     mad r6, c20[a0.x], r1.y, r5
//     mad r7, c21[a0.x], r1.z, r6
//     dp4 oPos.w, v0, c3
//     mad oD0, r7, v2, c22[a0.x]
float4x4 MVPMatrix : register(c0);
float4x4 ModelMatrix : register(c4);
float4 LightBlock[7] : register(c16);   // [0]-[2] directions, [3]-[5] colors, [6] ambient
int4 ZeroOneTwoThree : register(c23);        // the constants 0, 1, 2, 3

struct VS_INPUT
{
    float4 Position   : POSITION;
    float4 Normal     : NORMAL;
    float4 Color      : COLOR0;
};

struct VS_OUTPUT
{
    float4 Pos        : POSITION;
    float4 Color      : COLOR0;
};

// Three directional lights (the light directions are the rows of a matrix stored by columns) and ambient light.
float4 ThreeLights(float3 normal, int first)
{
    float3 level = normal.x * LightBlock[first + 0].xyz + normal.y * LightBlock[first + 1].xyz + normal.z * LightBlock[first + 2].xyz;
    level = max(level, ZeroOneTwoThree.x);
    return level.x * LightBlock[first + 3] + level.y * LightBlock[first + 4] + level.z * LightBlock[first + 5];
}

VS_OUTPUT LitGouraud(VS_INPUT i)
{
    VS_OUTPUT Out;
    Out.Pos = mul(i.Position, MVPMatrix);
    float3 normal = normalize(mul(i.Normal.xyz, (float3x3)ModelMatrix));
    int first = ZeroOneTwoThree.x;      // always 0
    Out.Color = ThreeLights(normal, first) * i.Color + LightBlock[first + 6];
    return Out;
}
#End

#Source "PS"
// Original assembly, default (disassembled):
//     ps_1_1
//     mov r0, v0
float4 LitGouraud(float4 Color : COLOR0) : COLOR0
{
    return Color;
}
#End

#Technique "default"
#VertexShader LitGouraud vs_1_1 source=VS
#End
#PixelShader LitGouraud ps_1_1 source=PS
#End
#End
