// LitTexture2IrradSkinSubSurfSpecGameface: player skin of the "game face", lit per vertex by the irradiance (color
// doubled) and tinted towards a subsurface color on the side away from SubSurfVec, plus a specular highlight (times
// the specular map) and a rim light from above that are added per pixel. The vertices are already skinned.
// Original: EA FIFA (eaglrm.o), Direct3D 8 assembly (the text is not stored; its disassembly is kept below as
// comments); translated to HLSL here with the original profiles except for the fog pixel shader.
// Verified with tools\verify.py (translations): all 8 programs are equivalent: 6 same outputs (checked symbolically),
// 2 same instructions apart from order, operand order or matrix macros.
//
// Techniques (the names are ours) and their implementations; the engine takes the first one the graphics card supports:
//   0 default   1: vertex and pixel shader; 2-3: fixed function only
//   1 fog       1: vertex and pixel shader; 2-3: fixed function only
//   2 simple    1: vertex and pixel shader; 2-3: fixed function only
//   3 highlight 1: vertex and pixel shader; 2: fixed function only, 2 passes; 3-4: fixed function only
// FIFA 07 selects fog while SGR::Fog is on, else default; simple for objects created while a certain global flag is
// set; highlight for the highlighted game face.
// The complete states of all implementations are in shaders_full.
//
// The rim light uses the direction of the subsurface light (c29). FIFA 08 reads c26 there, which is the subsurface
// color. FIFA 08 has only a texture-only shader under this name.
//
// The fog pixel shader is ps_2_0 here, ps_1_1 in the original. EA reads the amount of fog from the alpha of
// "texcoord", hoping for the w coordinate; Direct3D documents that alpha as always 1 in ps_1_1 (which would mean no
// fog), and the HLSL compiler refuses to read it.
//
// Names: the originals have no names; ours follow the later games' versions of these shaders or are descriptive.
// Struct type names are ours.

#Source "VS"
// Original assembly, default (disassembled):
//     vs_1_1
//     mov a0.x, c25.x
//     dp4 oPos.x, v0, c0
//     dp4 oPos.y, v0, c1
//     dp4 oPos.z, v0, c2
//     dp4 oPos.w, v0, c3
//     dp3 r0.x, v2, c21
//     dp3 r0.y, v2, c22
//     dp3 r0.z, v2, c23
//     dp3 r0.w, r0, r0
//     rsq r0.w, r0.w
//     mul r0, r0, r0.w
//     dp3 r8.x, v2, c29
//     dp3 r3.x, r0, c27
//     dp3 r3.y, r0, c30
//     mov r3.w, c28.w
//     lit r4, r3
//     mul oD1.xyz, c28, r4.z
//     mul r3, r0, r0
//     mul r4.yz, r0.yzzz, r0.x
//     mul r5.y, r0.y, r0.z
//     mov r6, c4[a0.x]
//     mad r6, c5[a0.x], r3.x, r6
//     mad r6, c6[a0.x], r3.y, r6
//     mad r6, c7[a0.x], r3.z, r6
//     mad r6, c8[a0.x], r4.y, r6
//     mad r6, c9[a0.x], r4.z, r6
//     mad r6, c10[a0.x], r5.y, r6
//     mad r6, c11[a0.x], r0.x, r6
//     mad r6, c12[a0.x], r0.y, r6
//     mad r7, c13[a0.x], r0.z, r6
//     mad r2.x, -r8.x, c26.w, c26.w
//     mad r7.xyz, -r7, r2.x, r7
//     mad r7.xyz, c26, r2.x, r7
//     mov r4, c25.xyxy
//     dp3 r4.x, v2, r4
//     max r4.x, r4.x, c25.x
//     mul r4.x, r4.x, r4.x
//     add r3.x, c25.y, -r8.x
//     mul oD1.w, r3.x, r4.x
//     mul oD0, r7, v3
//     mov oD0.w, v3.w
//     mov oT0, v4
//     mov oT1, v4
// Original assembly, fog (disassembled):
//     vs_1_1
//     dp4 oPos.x, v0, c0
//     dp4 oPos.y, v0, c1
//     dp4 oPos.z, v0, c2
//     dp4 oPos.w, v0, c3
//     dp4 r11.w, v0, c3
//     dp3 r0.x, v2, c21
//     dp3 r0.y, v2, c22
//     dp3 r0.z, v2, c23
//     dp3 r0.w, r0, r0
//     rsq r0.w, r0.w
//     mul r0, r0, r0.w
//     dp3 r8.x, v2, c29
//     dp3 r3.x, r0, c27
//     dp3 r3.y, r0, c30
//     mov r3.w, c28.w
//     lit r4, r3
//     mul oD1.xyz, c28, r4.z
//     mul r3, r0, r0
//     mul r4.yz, r0.yzzz, r0.x
//     mul r5.y, r0.y, r0.z
//     mov r6, c4
//     mad r6, c5, r3.x, r6
//     mad r6, c6, r3.y, r6
//     mad r6, c7, r3.z, r6
//     mad r6, c8, r4.y, r6
//     mad r6, c9, r4.z, r6
//     mad r6, c10, r5.y, r6
//     mad r6, c11, r0.x, r6
//     mad r6, c12, r0.y, r6
//     mad r7, c13, r0.z, r6
//     mad r2.x, -r8.x, c26.w, c26.w
//     mad r7.xyz, -r7, r2.x, r7
//     mad r7.xyz, c26, r2.x, r7
//     mov r4, c25.xyxy
//     dp3 r4.x, v2, r4
//     max r4.x, r4.x, c25.x
//     mul r4.x, r4.x, r4.x
//     add r3.x, c25.y, -r8.x
//     mul oD1.w, r3.x, r4.x
//     mul oD0, r7, v3
//     mov oD0.w, v3.w
//     mov oT0, v4
//     mov oT1, v4
//     dp4 r10.y, v0, c22
//     mad r8.w, r11.w, c31.x, c31.y
//     mul r9.y, r10.y, c34.y
//     min r9.y, r9.y, c34.x
//     mul r9, r9.y, c33
//     add r9, r9, c32
//     mov oT2.xyz, r9.xyzz
//     mul oT2.w, r9.w, r8.w
// Original assembly, highlight (disassembled):
//     vs_1_1
//     mov a0.x, c25.x
//     dp4 oPos.x, v0, c0
//     dp4 oPos.y, v0, c1
//     dp4 oPos.z, v0, c2
//     dp4 oPos.w, v0, c3
//     dp3 r0.x, v2, c21
//     dp3 r0.y, v2, c22
//     dp3 r0.z, v2, c23
//     dp3 r0.w, r0, r0
//     rsq r0.w, r0.w
//     mul r0, r0, r0.w
//     dp3 r8.x, v2, c29
//     dp3 r3.x, r0, c27
//     dp3 r3.y, r0, c30
//     mov r3.w, c28.w
//     lit r4, r3
//     mul oD1.xyz, c28, r4.z
//     mul r3, r0, r0
//     mul r4.yz, r0.yzzz, r0.x
//     mul r5.y, r0.y, r0.z
//     mov r6, c4[a0.x]
//     mad r6, c5[a0.x], r3.x, r6
//     mad r6, c6[a0.x], r3.y, r6
//     mad r6, c7[a0.x], r3.z, r6
//     mad r6, c8[a0.x], r4.y, r6
//     mad r6, c9[a0.x], r4.z, r6
//     mad r6, c10[a0.x], r5.y, r6
//     mad r6, c11[a0.x], r0.x, r6
//     mad r6, c12[a0.x], r0.y, r6
//     mad r7, c13[a0.x], r0.z, r6
//     mad r2.x, -r8.x, c26.w, c26.w
//     mad r7.xyz, -r7, r2.x, r7
//     mad r7.xyz, c26, r2.x, r7
//     mov r4, c25.xyxy
//     dp3 r4.x, v2, r4
//     max r4.x, r4.x, c25.x
//     mul r4.x, r4.x, r4.x
//     add r3.x, c25.y, -r8.x
//     mul oD1.w, r3.x, r4.x
//     mul oD0, r7, v3
//     mov oD0.w, v3.w
//     mov oT0, v4
//     mov oT1, v4
//     mov oT2, v4
float4x4 MVPMatrix : register(c0);
float4x4 ModelMatrix : register(c21);
float4 IrradBlock[10] : register(c4);
int4 ZeroOneTwoThree : register(c25);        // the constants 0, 1, 2, 3
float4 SubSurfColor : register(c26);        // rgb = color, w = strength
float4 LightVec : register(c27);
float4 SpecColor : register(c28);           // rgb = color, w = power
float4 SubSurfVec : register(c29);
#define RimVec SubSurfVec
float4 HalfVec : register(c30);
#ifdef FOG
float4 FogParameters[4] : register(c31);   // see FogColor
#endif

struct VS_INPUT
{
    float4 Position   : POSITION;
    float4 Normal     : NORMAL;
    float4 Color      : COLOR0;
    float4 TextureUV0 : TEXCOORD0;
};

struct VS_OUTPUT
{
    float4 Pos        : POSITION;
    float4 Diffuse    : COLOR0;
    float4 Specular   : COLOR1;
    float4 TextureUV0 : TEXCOORD0;
    float4 TextureUV1 : TEXCOORD1;
#ifdef HIGHLIGHT
    float4 TextureUV2 : TEXCOORD2;
#endif
#ifdef FOG
    float4 Fog        : TEXCOORD2;
#endif
};

// Irradiance for a unit normal: a quadratic polynomial in the normal (second-order spherical harmonics) with
// the 10 coefficients in IrradBlock; rgb = diffuse light.
// As in the original, the n.x * n.y term is missing: IrradBlock[4] gets n.x * n.z, like IrradBlock[5]. The assembly
// computes the products with "mul r4.yz, r0.yz, r0.x", meaning r4.y = n.y * n.x and r4.z = n.z * n.x, but a short
// source swizzle repeats its last component (.yz is .yzzz), so both get n.z * n.x.
float4 Irradiance(float3 n, int first)
{
    return IrradBlock[first + 0]
         + IrradBlock[first + 1] * (n.x * n.x) + IrradBlock[first + 2] * (n.y * n.y) + IrradBlock[first + 3] * (n.z * n.z)
         + IrradBlock[first + 4] * (n.x * n.z) + IrradBlock[first + 5] * (n.x * n.z) + IrradBlock[first + 6] * (n.y * n.z)
         + IrradBlock[first + 7] * n.x + IrradBlock[first + 8] * n.y + IrradBlock[first + 9] * n.z;
}

// Blinn-Phong highlight.
float3 SpecularLight(float3 normal)
{
    return SpecColor.rgb * lit(dot(normal, LightVec.xyz), dot(normal, HalfVec.xyz), SpecColor.w).z;
}

// Light from above on surfaces turned away from RimVec.
float RimLight(float3 normal)
{
    float up = max(dot(normal, ZeroOneTwoThree.xyx), ZeroOneTwoThree.x);
    return (ZeroOneTwoThree.y - dot(normal, RimVec.xyz)) * (up * up);
}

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

VS_OUTPUT LitTexture2IrradSkinSubSurfSpecGameface(VS_INPUT i)
{
    VS_OUTPUT Out;
    Out.Pos = mul(i.Position, MVPMatrix);
    float3 normal = normalize(mul(i.Normal.xyz, (float3x3)ModelMatrix));
#ifdef FOG
    int first = 0;
#else
    int first = ZeroOneTwoThree.x;      // always 0; EA indexes the coefficients with it in this version only
#endif
    float3 light = Irradiance(normal, first).rgb;
    light = lerp(light, SubSurfColor.rgb, SubSurfColor.w * (1 - dot(i.Normal.xyz, SubSurfVec.xyz)));
    Out.Diffuse = float4(light * i.Color.rgb, i.Color.a);
    Out.Specular = float4(SpecularLight(normal), RimLight(i.Normal.xyz));
    Out.TextureUV0 = i.TextureUV0;
    Out.TextureUV1 = i.TextureUV0;
#ifdef HIGHLIGHT
    Out.TextureUV2 = i.TextureUV0;
#endif
#ifdef FOG
    Out.Fog = FogColor(i.Position, Out.Pos.w);
#endif
    return Out;
}
#End

#Source "VS_SIMPLE"
// Original assembly, simple (disassembled):
//     vs_1_1
//     mov a0.x, c25.x
//     dp4 oPos.x, v0, c0
//     dp4 oPos.y, v0, c1
//     dp4 oPos.z, v0, c2
//     dp4 oPos.w, v0, c3
//     mov oD0, v3
//     mov oT0, v4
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
    float4 Color      : COLOR0;
    float4 TextureUV0 : TEXCOORD0;
};

// The assembly also loads the address register a0 from a constant and never uses it; HLSL cannot express that.
VS_OUTPUT LitTexture2IrradSkinSubSurfSpecGameface(VS_INPUT i)
{
    VS_OUTPUT Out;
    Out.Pos = mul(i.Position, MVPMatrix);
    Out.Color = i.Color;
    Out.TextureUV0 = i.TextureUV0;
    return Out;
}
#End

#Source "PS"
// Original assembly, default (disassembled):
//     ps_1_1
//     tex t0
//     tex t1
//     mul_x2 r0.xyz, v0, t0
//     + mul r0.w, v0, t0
//     mad r0.xyz, v1.w, c0, r0
//     mad r0.xyz, v1, t1, r0
// Original assembly, fog (disassembled):
//     ps_1_1
//     tex t0
//     tex t1
//     texcoord t2
//     mul_x2 r0.xyz, v0, t0
//     + mul r0.w, v0, t0
//     mad r0.xyz, v1.w, c0, r0
//     mad r0.xyz, v1, t1, r0
//     lrp r0.xyz, t2.w, r0, t2
// Original assembly, highlight (disassembled):
//     ps_1_1
//     tex t0
//     tex t1
//     tex t2
//     mul_x2 r0.xyz, v0, t0
//     + mul r0.w, v0, t0
//     mad r0.xyz, v1.w, c0, r0
//     mad r0.xyz, v1, t1, r0
//     mul_sat t2.w, t2.w, c1.w
//     lrp r0.xyz, t2.w, t2, r0
float4 RimColor : register(c0);
sampler2D texture0 : register(s0);
sampler2D specMap : register(s1);
#ifdef HIGHLIGHT
float4 HighlightConsts : register(c1);   // a = SGR::GameFace::HighlightAlpha
sampler2D highlightTexture : register(s2);
#endif

struct PS_INPUT
{
    float4 Diffuse    : COLOR0;
    float4 Specular   : COLOR1;
    float4 TextureUV0 : TEXCOORD0;
    float4 TextureUV1 : TEXCOORD1;
#ifdef HIGHLIGHT
    float4 TextureUV2 : TEXCOORD2;
#endif
#ifdef FOG
    float4 Fog        : TEXCOORD2;
#endif
};

float4 LitTexture2IrradSkinSubSurfSpecGameface(PS_INPUT i) : COLOR0
{
    float4 texCol0 = tex2D(texture0, i.TextureUV0.xy);
    float4 specCol = tex2D(specMap, i.TextureUV1.xy);
    float4 color = float4(i.Diffuse.rgb * texCol0.rgb * 2, i.Diffuse.a * texCol0.a);
    color.rgb += i.Specular.a * RimColor.rgb;
    color.rgb += i.Specular.rgb * specCol.rgb;
#ifdef HIGHLIGHT
    float4 highlight = tex2D(highlightTexture, i.TextureUV2.xy);
    color.rgb = lerp(color.rgb, highlight.rgb, saturate(highlight.a * HighlightConsts.a));
#endif
#ifdef FOG
    float4 fog = saturate(i.Fog);
    color.rgb = lerp(fog.rgb, color.rgb, fog.a);
#endif
    return color;
}
#End

#Source "PS_SIMPLE"
// Original assembly, simple (disassembled):
//     ps_1_1
//     tex t0
//     mul_x2 r0.xyz, v0, t0
//     mul r0.w, v0, t0
sampler2D texture0 : register(s0);

struct PS_INPUT
{
    float4 Color      : COLOR0;
    float4 TextureUV0 : TEXCOORD0;
};

float4 LitTexture2IrradSkinSubSurfSpecGameface(PS_INPUT i) : COLOR0
{
    float4 texCol = tex2D(texture0, i.TextureUV0.xy);
    float4 color = float4(texCol.rgb * i.Color.rgb * 2, texCol.a * i.Color.a);
    return color;
}
#End

#Technique "default"
#VertexShader LitTexture2IrradSkinSubSurfSpecGameface vs_1_1 source=VS
#End
#PixelShader LitTexture2IrradSkinSubSurfSpecGameface ps_1_1 source=PS
#End
#End

#Technique "fog"
#VertexShader LitTexture2IrradSkinSubSurfSpecGameface vs_1_1 source=VS FOG
#End
#PixelShader LitTexture2IrradSkinSubSurfSpecGameface ps_2_0 source=PS FOG
#End
#End

#Technique "simple"
#VertexShader LitTexture2IrradSkinSubSurfSpecGameface vs_1_1 source=VS_SIMPLE
#End
#PixelShader LitTexture2IrradSkinSubSurfSpecGameface ps_1_1 source=PS_SIMPLE
#End
#End

#Technique "highlight"
#VertexShader LitTexture2IrradSkinSubSurfSpecGameface vs_1_1 source=VS HIGHLIGHT
#End
#PixelShader LitTexture2IrradSkinSubSurfSpecGameface ps_1_1 source=PS HIGHLIGHT
#End
#End
