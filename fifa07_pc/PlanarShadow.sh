// PlanarShadow: projected shadow of static geometry, flat color with a height-based alpha fade.
// Original: EA FIFA (eaglrm.o), Direct3D 8 assembly (the text is not stored; its disassembly is kept below as
// comments); translated to HLSL here with the original profiles.
// Verified with tools\verify.py (translations): all 9 programs are equivalent: 6 same outputs (checked symbolically),
// 3 same code.
//
// Techniques (the names are ours) and their implementations; the engine takes the first one the graphics card supports:
//   0 default   1: vertex and pixel shader; 2: vertex shader, fixed-function pixels; 3-4: fixed function only
//   1 fog       1: vertex and pixel shader; 2: vertex shader, fixed-function pixels; 3-4: fixed function only
//   2 simple    1: vertex and pixel shader; 2: vertex shader, fixed-function pixels; 3-4: fixed function only
// FIFA 07 selects fog while SGR::Fog is on, else default; simple for objects created while a certain global flag is
// set.
// The complete states of all implementations are in shaders_full.
//
// Names: the originals have no names; ours follow the later games' versions of these shaders or are descriptive.
// Struct type names are ours.

#Source "VS"
// Original assembly, default, default_2, fog_2, simple, simple_2 (disassembled):
//     vs_1_1
//     mul r1.x, v0.y, c17.z
//     min r1.x, r1.x, c18.y
//     mov oD0.xyz, c16.xyzz
//     mad oD0.w, c17.y, r1.x, c17.x
//     m4x4 oPos, v0, c0
// Original assembly, fog (disassembled):
//     vs_1_1
//     mul r1.x, v0.y, c17.z
//     min r1.x, r1.x, c18.y
//     mov r2.xyz, c16.xyzz
//     mad oD0.w, c17.y, r1.x, c17.x
//     m4x4 r11, v0, c0
//     mov oPos, r11
//     dp4 r10.y, v0, c5
//     mad r8.w, r11.w, c19.x, c19.y
//     mul r9.y, r10.y, c22.y
//     min r9.y, r9.y, c22.x
//     mul r9, r9.y, c21
//     add r9, r9, c20
//     mov r1.xyz, r9.xyzz
//     mul r1.w, r9.w, r8.w
//     max r1.w, r1.w, c18.x
//     mad r1.xyz, -r1.w, r1, r1
//     mad oD0.xyz, r1.w, r2, r1
float4x4 MVPMatrix : register(c0);
float4 IrradBlock[3] : register(c16);       // [0].xyz = color; alpha = [1].x + [1].y * min(height * [1].z, [2].y)
#ifdef FOG
float4x4 ModelMatrix : register(c4);
float4 FogParameters[4] : register(c19);   // see FogColor
#endif

struct VS_INPUT
{
    float4 Position   : POSITION;
};

struct VS_OUTPUT
{
    float4 Pos        : POSITION;
    float4 Color      : COLOR0;
};

#ifdef FOG
// Distance fog whose color and density also change with the height; rgb = fog color, a = visibility (1 = no fog).
// FogParameters: [0].xy = scale and bias of the distance, [1] = value at height 0, [2] = change with the height,
// [3].x = highest level, [3].y = scale of the height.
float4 FogColor(float4 position, float distance)
{
    float level = min(mul(position, ModelMatrix).y * FogParameters[3].y, FogParameters[3].x);
    float4 fog = level * FogParameters[2] + FogParameters[1];
    fog.a *= distance * FogParameters[0].x + FogParameters[0].y;
    return fog;
}
#endif

VS_OUTPUT PlanarShadow(VS_INPUT i)
{
    VS_OUTPUT Out;
    Out.Pos = mul(i.Position, MVPMatrix);
    float temp = min(i.Position.y * IrradBlock[1].z, IrradBlock[2].y);
    float3 color = IrradBlock[0].xyz;
#ifdef FOG
    float4 fog = FogColor(i.Position, Out.Pos.w);
    color = lerp(fog.rgb, color, max(fog.a, IrradBlock[2].x));
#endif
    Out.Color = float4(color, IrradBlock[1].x + IrradBlock[1].y * temp);
    return Out;
}
#End

#Source "PS"
// Original assembly, default, fog, simple (disassembled):
//     ps_1_1
//     mov r0, v0
float4 PlanarShadow(float4 Color : COLOR0) : COLOR0
{
    return Color;
}
#End

#Technique "default"
// state: TransparencyMethod = 1
// state: DstBlend = INVSRCALPHA
// state: SrcBlend = SRCALPHA
#VertexShader PlanarShadow vs_1_1 source=VS
#End
#PixelShader PlanarShadow ps_1_1 source=PS
#End
#End

#Technique "default_2"
// state: TransparencyMethod = 1
// state: DstBlend = INVSRCALPHA
// state: SrcBlend = SRCALPHA
#VertexShader PlanarShadow vs_1_1 source=VS
#End
// pixels: fixed function
//   stage 0: color SELECTARG2(DIFFUSE), alpha SELECTARG2(DIFFUSE)
#End

#Technique "fog"
#VertexShader PlanarShadow vs_1_1 source=VS FOG
#End
#PixelShader PlanarShadow ps_1_1 source=PS
#End
#End

#Technique "fog_2"
// state: TransparencyMethod = 1
// state: DstBlend = INVSRCALPHA
// state: SrcBlend = SRCALPHA
#VertexShader PlanarShadow vs_1_1 source=VS
#End
// pixels: fixed function
//   stage 0: color SELECTARG2(DIFFUSE), alpha SELECTARG2(DIFFUSE)
#End

#Technique "simple"
// state: TransparencyMethod = 1
// state: DstBlend = INVSRCALPHA
// state: SrcBlend = SRCALPHA
#VertexShader PlanarShadow vs_1_1 source=VS
#End
#PixelShader PlanarShadow ps_1_1 source=PS
#End
#End

#Technique "simple_2"
// state: TransparencyMethod = 1
// state: DstBlend = INVSRCALPHA
// state: SrcBlend = SRCALPHA
#VertexShader PlanarShadow vs_1_1 source=VS
#End
// pixels: fixed function
//   stage 0: color SELECTARG2(DIFFUSE), alpha SELECTARG2(DIFFUSE)
#End
