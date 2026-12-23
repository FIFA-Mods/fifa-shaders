// XFadeScrollTexture: scrolling texture (UV offset), modulated by the vertex color (color doubled).
// Original: EA FIFA (eaglrm.o), Direct3D 8 assembly (the text is not stored; its disassembly is kept below as
// comments); translated to HLSL here with the original profiles except for the fog pixel shader.
// Verified with tools\verify.py (translations): all 7 programs are equivalent: 5 same instructions apart from order,
// operand order or matrix macros, 2 same outputs (checked symbolically).
//
// Techniques (the names are ours) and their implementations; the engine takes the first one the graphics card supports:
//   0 default   1: vertex and pixel shader; 2-3: fixed function only
//   1 fog       1: vertex and pixel shader; 2: vertex shader, fixed-function pixels; 3: fixed function only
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
// Original assembly, default, fog_2, simple (disassembled):
//     vs_1_1
//     m4x4 oPos, v0, c0
//     add oT0, v2, c4
//     mov oD0, v1
// Original assembly, fog (disassembled):
//     vs_1_1
//     m4x4 r11, v0, c0
//     mov oPos, r11
//     add oT0, v2, c4
//     mov oD0, v1
//     dp4 r10.y, v0, c8
//     mad r8.w, r11.w, c11.x, c11.y
//     mul r9.y, r10.y, c14.y
//     min r9.y, r9.y, c14.x
//     mul r9, r9.y, c13
//     add r9, r9, c12
//     mov oT1.xyz, r9.xyzz
//     mul oT1.w, r9.w, r8.w
float4x4 MVPMatrix : register(c0);
float4 UVOffset0 : register(c4);    // texture scroll
#ifdef FOG
float4x4 ModelMatrix : register(c7);
float4 FogParameters[4] : register(c11);   // see FogColor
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

VS_OUTPUT XFadeScrollTexture(VS_INPUT i)
{
    VS_OUTPUT Out;
    Out.Pos = mul(i.Position, MVPMatrix);
    Out.TextureUV0 = i.TextureUV0 + UVOffset0;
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
sampler2D XFadeScrollTextureSampler : register(s0);

struct PS_INPUT
{
    float4 Color      : COLOR0;
    float4 TextureUV0 : TEXCOORD0;
#ifdef FOG
    float4 Fog        : TEXCOORD1;
#endif
};

float4 XFadeScrollTexture(PS_INPUT i) : COLOR0
{
    float4 texCol = tex2D(XFadeScrollTextureSampler, i.TextureUV0.xy);
    float4 color = float4(texCol.rgb * i.Color.rgb * 2, texCol.a * i.Color.a);
#ifdef FOG
    float4 fog = saturate(i.Fog);
    color.rgb = lerp(fog.rgb, color.rgb, fog.a);
#endif
    return color;
}
#End

#Technique "default"
#VertexShader XFadeScrollTexture vs_1_1 source=VS
#End
#PixelShader XFadeScrollTexture ps_1_1 source=PS
#End
#End

#Technique "fog"
#VertexShader XFadeScrollTexture vs_1_1 source=VS FOG
#End
#PixelShader XFadeScrollTexture ps_2_0 source=PS FOG
#End
#End

#Technique "fog_2"
#VertexShader XFadeScrollTexture vs_1_1 source=VS
#End
// pixels: fixed function
//   stage 0: color MODULATE2X(TEXTURE, DIFFUSE), alpha MODULATE(TEXTURE, DIFFUSE)
#End

#Technique "simple"
#VertexShader XFadeScrollTexture vs_1_1 source=VS
#End
#PixelShader XFadeScrollTexture ps_1_1 source=PS
#End
#End
