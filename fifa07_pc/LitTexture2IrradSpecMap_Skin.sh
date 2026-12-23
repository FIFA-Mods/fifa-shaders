// LitTexture2IrradSpecMap_Skin: player kit with a second texture blended over the first by its alpha, lit per vertex
// by the irradiance (color doubled), plus a specular highlight (times the specular map) and a rim light from above
// that are added per pixel. The vertices are already skinned.
// Original: EA FIFA (eaglrm.o), Direct3D 8 assembly (the text is not stored; its disassembly is kept below as
// comments); translated to HLSL here with the original profiles except for the fog pixel shader.
// Verified with tools\verify.py (translations): all 10 programs are equivalent: 5 same outputs (checked
// symbolically), 5 same instructions apart from order, operand order or matrix macros.
//
// Techniques (the names are ours) and their implementations; the engine takes the first one the graphics card supports:
//   0 default   1: vertex and pixel shader; 2, 4-6: fixed function only; 3: fixed function only, 2 passes
//   1 fog       1: vertex and pixel shader; 2, 5-7: fixed function only; 3: fixed function only, 2 passes; 4: vertex
//               shader, fixed-function pixels, 3 passes
//   2 simple    1: vertex and pixel shader; 2: vertex shader, fixed-function pixels; 3: vertex shader, fixed-function
//               pixels, 2 passes; 4: fixed function only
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
// Original assembly, default (disassembled):
//     vs_1_1
//     mov a0.x, c25.x
//     dp4 oPos.x, v0, c0
//     dp4 oPos.y, v0, c1
//     dp4 oPos.z, v0, c2
//     dp4 oPos.w, v0, c3
//     dp3 r0.x, v2, c4
//     dp3 r0.y, v2, c5
//     dp3 r0.z, v2, c6
//     dp3 r0.w, r0, r0
//     rsq r0.w, r0.w
//     mul r0, r0, r0.w
//     dp3 r3.x, r0, c26
//     dp3 r3.y, r0, c29
//     mov r3.w, c27.w
//     lit r4, r3
//     mul oD1.xyz, c27, r4.z
//     mul r3, r0, r0
//     mul r4.yz, r0.yzzz, r0.x
//     mul r5.y, r0.y, r0.z
//     mov r6, c8[a0.x]
//     mad r6, c9[a0.x], r3.x, r6
//     mad r6, c10[a0.x], r3.y, r6
//     mad r6, c11[a0.x], r3.z, r6
//     mad r6, c12[a0.x], r4.y, r6
//     mad r6, c13[a0.x], r4.z, r6
//     mad r6, c14[a0.x], r5.y, r6
//     mad r6, c15[a0.x], r0.x, r6
//     mad r6, c16[a0.x], r0.y, r6
//     mad r7, c17[a0.x], r0.z, r6
//     mov r4, c25.xyxy
//     dp3 r4.x, v2, r4
//     max r4.x, r4.x, c25.x
//     mul r4.x, r4.x, r4.x
//     dp3 r3.x, v2, c28
//     add r3.x, c25.y, -r3.x
//     mul oD1.w, r3.x, r4.x
//     mul oD0, r7, v3
//     mov oD0.w, v3.w
//     mov oT0, v4
//     mov oT1, v5
//     mov oT2, v4
// Original assembly, fog (disassembled):
//     vs_1_1
//     dp4 oPos.x, v0, c0
//     dp4 oPos.y, v0, c1
//     dp4 oPos.z, v0, c2
//     dp4 oPos.w, v0, c3
//     dp4 r11.w, v0, c3
//     dp3 r0.x, v2, c4
//     dp3 r0.y, v2, c5
//     dp3 r0.z, v2, c6
//     dp3 r0.w, r0, r0
//     rsq r0.w, r0.w
//     mul r0, r0, r0.w
//     dp3 r3.x, r0, c26
//     dp3 r3.y, r0, c29
//     mov r3.w, c27.w
//     lit r4, r3
//     mul oD1.xyz, c27, r4.z
//     mul r3, r0, r0
//     mul r4.yz, r0.yzzz, r0.x
//     mul r5.y, r0.y, r0.z
//     mov r6, c8
//     mad r6, c9, r3.x, r6
//     mad r6, c10, r3.y, r6
//     mad r6, c11, r3.z, r6
//     mad r6, c12, r4.y, r6
//     mad r6, c13, r4.z, r6
//     mad r6, c14, r5.y, r6
//     mad r6, c15, r0.x, r6
//     mad r6, c16, r0.y, r6
//     mad r7, c17, r0.z, r6
//     mov r4, c25.xyxy
//     dp3 r4.x, v2, r4
//     max r4.x, r4.x, c25.x
//     mul r4.x, r4.x, r4.x
//     dp3 r3.x, v2, c28
//     add r3.x, c25.y, -r3.x
//     mul oD1.w, r3.x, r4.x
//     mul oD0, r7, v3
//     mov oD0.w, v3.w
//     mov oT0, v4
//     mov oT1, v5
//     mov oT2, v4
//     dp4 r10.y, v0, c5
//     mad r8.w, r11.w, c30.x, c30.y
//     mul r9.y, r10.y, c33.y
//     min r9.y, r9.y, c33.x
//     mul r9, r9.y, c32
//     add r9, r9, c31
//     mov oT3.xyz, r9.xyzz
//     mul oT3.w, r9.w, r8.w
float4x4 MVPMatrix : register(c0);
float4x4 ModelMatrix : register(c4);
float4 IrradBlock[10] : register(c8);
int4 ZeroOneTwoThree : register(c25);        // the constants 0, 1, 2, 3
float4 LightVec : register(c26);
float4 SpecColor : register(c27);           // rgb = color, w = power
float4 RimVec : register(c28);
float4 HalfVec : register(c29);
#ifdef FOG
float4 FogParameters[4] : register(c30);   // see FogColor
#endif

struct VS_INPUT
{
    float4 Position   : POSITION;
    float4 Normal     : NORMAL;
    float4 Color      : COLOR0;
    float4 TextureUV0 : TEXCOORD0;
    float4 TextureUV1 : TEXCOORD1;
};

struct VS_OUTPUT
{
    float4 Pos        : POSITION;
    float4 Diffuse    : COLOR0;
    float4 Specular   : COLOR1;
    float4 TextureUV0 : TEXCOORD0;
    float4 TextureUV1 : TEXCOORD1;
    float4 TextureUV2 : TEXCOORD2;
#ifdef FOG
    float4 Fog        : TEXCOORD3;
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

VS_OUTPUT LitTexture2IrradSpecMap_Skin(VS_INPUT i)
{
    VS_OUTPUT Out;
    Out.Pos = mul(i.Position, MVPMatrix);
    float3 normal = normalize(mul(i.Normal.xyz, (float3x3)ModelMatrix));
#ifdef FOG
    int first = 0;
#else
    int first = ZeroOneTwoThree.x;      // always 0; EA indexes the coefficients with it in this version only
#endif
    Out.Diffuse = float4(Irradiance(normal, first).rgb * i.Color.rgb, i.Color.a);
    Out.Specular = float4(SpecularLight(normal), RimLight(i.Normal.xyz));
    Out.TextureUV0 = i.TextureUV0;
    Out.TextureUV1 = i.TextureUV1;
    Out.TextureUV2 = i.TextureUV0;
#ifdef FOG
    Out.Fog = FogColor(i.Position, Out.Pos.w);
#endif
    return Out;
}
#End

#Source "VS_PASS2"
// Original assembly, fog_4_pass2 (disassembled):
//     vs_1_1
//     dp4 oPos.x, v0, c0
//     dp4 oPos.y, v0, c1
//     dp4 oPos.z, v0, c2
//     dp4 oPos.w, v0, c3
//     mov oT0, v5
float4x4 MVPMatrix : register(c0);

struct VS_INPUT
{
    float4 Position   : POSITION;
    float4 TextureUV1 : TEXCOORD1;
};

struct VS_OUTPUT
{
    float4 Pos        : POSITION;
    float4 TextureUV0 : TEXCOORD0;
};

// Second pass of a two-texture kit on cards with one texture stage: only the second texture.
VS_OUTPUT LitTexture2IrradSpecMap_Skin(VS_INPUT i)
{
    VS_OUTPUT Out;
    Out.Pos = mul(i.Position, MVPMatrix);
    Out.TextureUV0 = i.TextureUV1;
    return Out;
}
#End

#Source "VS_SIMPLE"
// Original assembly, simple, simple_2 (disassembled):
//     vs_1_1
//     m4x4 oPos, v0, c0
//     mov oD0, v3
//     mov oD1, v3.w
//     mov oT0, v4
//     mov oT1, v5
float4x4 MVPMatrix : register(c0);

struct VS_INPUT
{
    float4 Position   : POSITION;
    float4 Color      : COLOR0;
    float4 TextureUV0 : TEXCOORD0;
    float4 TextureUV1 : TEXCOORD1;
};

struct VS_OUTPUT
{
    float4 Pos        : POSITION;
    float4 Diffuse    : COLOR0;
    float4 Specular   : COLOR1;
    float4 TextureUV0 : TEXCOORD0;
    float4 TextureUV1 : TEXCOORD1;
};

VS_OUTPUT LitTexture2IrradSpecMap_Skin(VS_INPUT i)
{
    VS_OUTPUT Out;
    Out.Pos = mul(i.Position, MVPMatrix);
    Out.Diffuse = i.Color;
    Out.Specular = i.Color.a;
    Out.TextureUV0 = i.TextureUV0;
    Out.TextureUV1 = i.TextureUV1;
    return Out;
}
#End

#Source "VS_SIMPLE_PASS1"
// Original assembly, simple_3_pass1 (disassembled):
//     vs_1_1
//     m4x4 oPos, v0, c0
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

VS_OUTPUT LitTexture2IrradSpecMap_Skin(VS_INPUT i)
{
    VS_OUTPUT Out;
    Out.Pos = mul(i.Position, MVPMatrix);
    Out.Color = i.Color;
    Out.TextureUV0 = i.TextureUV0;
    return Out;
}
#End

#Source "VS_SIMPLE_PASS2"
// Original assembly, simple_3_pass2 (disassembled):
//     vs_1_1
//     m4x4 oPos, v0, c0
//     mov oD0, v3.w
//     mov oT0, v5
float4x4 MVPMatrix : register(c0);

struct VS_INPUT
{
    float4 Position   : POSITION;
    float4 Color      : COLOR0;
    float4 TextureUV1 : TEXCOORD1;
};

struct VS_OUTPUT
{
    float4 Pos        : POSITION;
    float4 Color      : COLOR0;
    float4 TextureUV0 : TEXCOORD0;
};

VS_OUTPUT LitTexture2IrradSpecMap_Skin(VS_INPUT i)
{
    VS_OUTPUT Out;
    Out.Pos = mul(i.Position, MVPMatrix);
    Out.Color = i.Color.a;
    Out.TextureUV0 = i.TextureUV1;
    return Out;
}
#End

#Source "PS"
// Original assembly, default (disassembled):
//     ps_1_1
//     tex t0
//     tex t1
//     tex t2
//     mul r0, v0, t1
//     mul r1, v0, t0
//     lrp_x2 r0.xyz, t1.w, r0, r1
//     mov r0.w, t0.w
//     mad r0.xyz, v1.w, c0, r0
//     mad r0.xyz, v1, t2, r0
// Original assembly, fog (disassembled):
//     ps_1_1
//     tex t0
//     tex t1
//     tex t2
//     texcoord t3
//     lrp r0.xyz, t1.w, t1, t0
//     mul_x2 r0.xyz, r0, v0
//     + mul r0.w, v0, t0
//     mad r0.xyz, v1.w, c0, r0
//     mad r0.xyz, v1, t2, r0
//     lrp r0.xyz, t3.w, r0, t3
float4 RimColor : register(c0);
sampler2D texture0 : register(s0);
sampler2D texture1 : register(s1);   // blended over texture0 by its alpha
sampler2D specMap : register(s2);

struct PS_INPUT
{
    float4 Diffuse    : COLOR0;
    float4 Specular   : COLOR1;
    float4 TextureUV0 : TEXCOORD0;
    float4 TextureUV1 : TEXCOORD1;
    float4 TextureUV2 : TEXCOORD2;
#ifdef FOG
    float4 Fog        : TEXCOORD3;
#endif
};

float4 LitTexture2IrradSpecMap_Skin(PS_INPUT i) : COLOR0
{
    float4 texCol0 = tex2D(texture0, i.TextureUV0.xy);
    float4 texCol1 = tex2D(texture1, i.TextureUV1.xy);
    float4 specCol = tex2D(specMap, i.TextureUV2.xy);
#ifdef FOG
    float4 color = float4(lerp(texCol0.rgb, texCol1.rgb, texCol1.a) * i.Diffuse.rgb * 2, texCol0.a * i.Diffuse.a);
#else
    float4 color = float4(lerp(i.Diffuse.rgb * texCol0.rgb, i.Diffuse.rgb * texCol1.rgb, texCol1.a) * 2, texCol0.a);
#endif
    color.rgb += i.Specular.a * RimColor.rgb;
    color.rgb += i.Specular.rgb * specCol.rgb;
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
//     tex t1
//     mul r0, v0, t1
//     mul r1, v0, t0
//     lrp_x2 r0.xyz, t1.w, r0, r1
//     mov r0.w, t0.w
sampler2D texture0 : register(s0);
sampler2D texture1 : register(s1);   // blended over texture0 by its alpha

struct PS_INPUT
{
    float4 Diffuse    : COLOR0;
    float4 TextureUV0 : TEXCOORD0;
    float4 TextureUV1 : TEXCOORD1;
};

float4 LitTexture2IrradSpecMap_Skin(PS_INPUT i) : COLOR0
{
    float4 texCol0 = tex2D(texture0, i.TextureUV0.xy);
    float4 texCol1 = tex2D(texture1, i.TextureUV1.xy);
    return float4(lerp(i.Diffuse.rgb * texCol0.rgb, i.Diffuse.rgb * texCol1.rgb, texCol1.a) * 2, texCol0.a);
}
#End

#Technique "default"
#VertexShader LitTexture2IrradSpecMap_Skin vs_1_1 source=VS
#End
#PixelShader LitTexture2IrradSpecMap_Skin ps_1_1 source=PS
#End
#End

#Technique "fog"
#VertexShader LitTexture2IrradSpecMap_Skin vs_1_1 source=VS FOG
#End
#PixelShader LitTexture2IrradSpecMap_Skin ps_2_0 source=PS FOG
#End
#End

#Technique "fog_4_pass2"
// state: SrcBlend = SRCALPHA
// state: DstBlend = INVSRCALPHA
#VertexShader LitTexture2IrradSpecMap_Skin vs_1_1 source=VS_PASS2
#End
// pixels: fixed function
//   stage 0: color SELECTARG1(TEXTURE), alpha SELECTARG1(TEXTURE)
#End

#Technique "simple"
#VertexShader LitTexture2IrradSpecMap_Skin vs_1_1 source=VS_SIMPLE
#End
#PixelShader LitTexture2IrradSpecMap_Skin ps_1_1 source=PS_SIMPLE
#End
#End

#Technique "simple_2"
#VertexShader LitTexture2IrradSpecMap_Skin vs_1_1 source=VS_SIMPLE
#End
// pixels: fixed function
//   stage 0: color MODULATE2X(TEXTURE, DIFFUSE), alpha MODULATE(TEXTURE, DIFFUSE)
//   stage 1: color BLENDTEXTUREALPHA(TEXTURE, CURRENT), alpha DISABLE
#End

#Technique "simple_3_pass1"
// state: SrcBlend = ONE
// state: DstBlend = ZERO
#VertexShader LitTexture2IrradSpecMap_Skin vs_1_1 source=VS_SIMPLE_PASS1
#End
// pixels: fixed function
//   stage 0: color MODULATE2X(TEXTURE, DIFFUSE), alpha MODULATE(TEXTURE, DIFFUSE)
#End

#Technique "simple_3_pass2"
// state: SrcBlend = SRCALPHA
// state: DstBlend = INVSRCALPHA
#VertexShader LitTexture2IrradSpecMap_Skin vs_1_1 source=VS_SIMPLE_PASS2
#End
// pixels: fixed function
//   stage 0: color SELECTARG1(TEXTURE), alpha SELECTARG1(TEXTURE)
#End
