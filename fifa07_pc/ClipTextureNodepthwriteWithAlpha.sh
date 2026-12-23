// ClipTextureNodepthwriteWithAlpha: textured geometry with alpha, modulated by the vertex color (color doubled), no
// depth writes.
// Original: EA FIFA (eaglrm.o), Direct3D 8 assembly (the text is not stored; its disassembly is kept below as
// comments); translated to HLSL here with the original profiles except for the fog pixel shader.
// Verified with tools\verify.py (translations): all 6 programs are equivalent: 4 same instructions apart from order,
// operand order or matrix macros, 2 same outputs (checked symbolically).
//
// Techniques (the names are ours) and their implementations; the engine takes the first one the graphics card supports:
//   0 default   1: vertex and pixel shader; 2-3: fixed function only
//   1 fog       1: vertex and pixel shader; 2-3: fixed function only
//   2 simple    1: vertex and pixel shader; 2-3: fixed function only
// FIFA 07 selects fog while SGR::Fog is on, else default; simple for objects created while a certain global flag is
// set.
// The complete states of all implementations are in shaders_full.
//
// The fog pixel shader is ps_2_0 here, ps_1_1 in the original. EA reads the amount of fog from the alpha of
// "texcoord", hoping for the w coordinate; Direct3D documents that alpha as always 1 in ps_1_1 (which would mean no
// fog), and the HLSL compiler refuses to read it.
//
// Names: the originals have no names; ours follow the later games' versions of these shaders or are descriptive.
// Struct type names are ours.

#Source "VS"
// Original assembly, default, simple (disassembled):
//     vs_1_1
//     m4x4 oPos, v0, c0
//     mov oT0, v2
//     mov oD0, v1
// Original assembly, fog (disassembled):
//     vs_1_1
//     m4x4 r11, v0, c0
//     mov oPos, r11
//     mov oT0, v2
//     mov oD0, v1
//     dp4 r10.y, v0, c5
//     mad r8.w, r11.w, c8.x, c8.y
//     mul r9.y, r10.y, c11.y
//     min r9.y, r9.y, c11.x
//     mul r9, r9.y, c10
//     add r9, r9, c9
//     mov oT1.xyz, r9.xyzz
//     mul oT1.w, r9.w, r8.w
float4x4 MVPMatrix : register(c0);
#ifdef FOG
float4x4 ModelMatrix : register(c4);
float4 FogParameters[4] : register(c8);   // see FogColor
#endif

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
#ifdef FOG
    float4 Fog        : TEXCOORD1;
#endif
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

VS_OUTPUT ClipTextureNodepthwriteWithAlpha(VS_INPUT i)
{
    VS_OUTPUT Out;
    Out.Pos = mul(i.Position, MVPMatrix);
    Out.TextureUV0 = i.TextureUV0;
    Out.Color = i.Color;
#ifdef FOG
    Out.Fog = FogColor(i.Position, Out.Pos.w);
#endif
    return Out;
}
#End

#Source "PS"
// Original assembly, default, simple (disassembled):
//     ps_1_1
//     tex t0
//     mul_x2 r0.xyz, v0, t0
//     mul r0.w, v0, t0
// Original assembly, fog (disassembled):
//     ps_1_1
//     tex t0
//     texcoord t1
//     mul_x2 r0.xyz, v0, t0
//     + mul r0.w, v0, t0
//     lrp r0.xyz, t1.w, r0, t1
sampler2D ClipTextureNodepthwriteWithAlphaSampler : register(s0);

struct PS_INPUT
{
    float4 Color      : COLOR0;
    float4 TextureUV0 : TEXCOORD0;
#ifdef FOG
    float4 Fog        : TEXCOORD1;
#endif
};

float4 ClipTextureNodepthwriteWithAlpha(PS_INPUT i) : COLOR0
{
    float4 texCol = tex2D(ClipTextureNodepthwriteWithAlphaSampler, i.TextureUV0.xy);
    float4 color = float4(texCol.rgb * i.Color.rgb * 2, texCol.a * i.Color.a);
#ifdef FOG
    float4 fog = saturate(i.Fog);
    color.rgb = lerp(fog.rgb, color.rgb, fog.a);
#endif
    return color;
}
#End

#Technique "default"
#VertexShader ClipTextureNodepthwriteWithAlpha vs_1_1 source=VS
#End
#PixelShader ClipTextureNodepthwriteWithAlpha ps_1_1 source=PS
#End
#End

#Technique "fog"
#VertexShader ClipTextureNodepthwriteWithAlpha vs_1_1 source=VS FOG
#End
#PixelShader ClipTextureNodepthwriteWithAlpha ps_2_0 source=PS FOG
#End
#End

#Technique "simple"
#VertexShader ClipTextureNodepthwriteWithAlpha vs_1_1 source=VS
#End
#PixelShader ClipTextureNodepthwriteWithAlpha ps_1_1 source=PS
#End
#End
