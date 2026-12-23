// LitTexture2x: textured geometry lit per vertex by the irradiance (color doubled, plus specular).
// Original: EA FIFA (eaglrm.o), Direct3D 8 assembly (the text is not stored; its disassembly is kept below as
// comments); translated to HLSL here with the original profiles except for the fog pixel shader.
// Verified with tools\verify.py (translations): all 6 programs are equivalent: 4 same outputs (checked symbolically),
// 1 same outputs (checked symbolically; oD1.w not written by the original), 1 same instructions apart from order,
// operand order or matrix macros.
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
// Original assembly, default (disassembled):
//     vs_1_1
//     mov a0.x, c33.x
//     dp4 oPos.x, v0, c0
//     dp4 oPos.y, v0, c1
//     dp4 oPos.z, v0, c2
//     dp4 oPos.w, v0, c3
//     dp3 r0.x, v1, c4
//     dp3 r0.y, v1, c5
//     dp3 r0.z, v1, c6
//     dp3 r0.w, r0, r0
//     rsq r0.w, r0.w
//     mul r0, r0, r0.w
//     mul r3, r0, r0
//     mul r4.yz, r0.yzzz, r0.x
//     mul r5.y, r0.y, r0.z
//     mov r6, c16[a0.x]
//     mad r6, c17[a0.x], r3.x, r6
//     mad r6, c18[a0.x], r3.y, r6
//     mad r6, c19[a0.x], r3.z, r6
//     mad r6, c20[a0.x], r4.y, r6
//     mad r6, c21[a0.x], r4.z, r6
//     mad r6, c22[a0.x], r5.y, r6
//     mad r6, c23[a0.x], r0.x, r6
//     mad r6, c24[a0.x], r0.y, r6
//     mad r7, c25[a0.x], r0.z, r6
//     mul oD0, r7, v2
//     mov oD0.w, v2.w
//     mov oD1, r7.w
//     mov oD1.w, v2.w
//     mov oT0, v3
// Original assembly, fog (disassembled):
//     vs_1_1
//     dp4 oPos.x, v0, c0
//     dp4 oPos.y, v0, c1
//     dp4 oPos.z, v0, c2
//     dp4 oPos.w, v0, c3
//     dp4 r11.w, v0, c3
//     dp3 r0.x, v1, c4
//     dp3 r0.y, v1, c5
//     dp3 r0.z, v1, c6
//     dp3 r0.w, r0, r0
//     rsq r0.w, r0.w
//     mul r0, r0, r0.w
//     mul r3, r0, r0
//     mul r4.yz, r0.yzzz, r0.x
//     mul r5.y, r0.y, r0.z
//     mov r6, c16
//     mad r6, c17, r3.x, r6
//     mad r6, c18, r3.y, r6
//     mad r6, c19, r3.z, r6
//     mad r6, c20, r4.y, r6
//     mad r6, c21, r4.z, r6
//     mad r6, c22, r5.y, r6
//     mad r6, c23, r0.x, r6
//     mad r6, c24, r0.y, r6
//     mad r7, c25, r0.z, r6
//     mul oD0, r7, v2
//     mov oD0.w, v2.w
//     mul oD1.xyz, r7.w, c38.y
//     mov oT0, v3
//     dp4 r10.y, v0, c5
//     mad r8.w, r11.w, c34.x, c34.y
//     mul r9.y, r10.y, c37.y
//     min r9.y, r9.y, c37.x
//     mul r9, r9.y, c36
//     add r9, r9, c35
//     mov oT1.xyz, r9.xyzz
//     mul oT1.w, r9.w, r8.w
float4x4 MVPMatrix : register(c0);
float4x4 ModelMatrix : register(c4);
float4 IrradBlock[10] : register(c16);
#ifndef FOG
int4 ZeroOneTwoThree : register(c33);        // the constants 0, 1, 2, 3
#endif
#ifdef FOG
float4 FogParameters[4] : register(c34);   // see FogColor
#endif
#ifdef FOG
float4 SpecularConsts : register(c38);     // y = strength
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
#ifdef FOG
    float4 Fog        : TEXCOORD1;
#endif
};

// Irradiance for a unit normal: a quadratic polynomial in the normal (second-order spherical harmonics) with
// the 10 coefficients in IrradBlock; rgb = diffuse light, w = specular level.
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

VS_OUTPUT LitTexture2x(VS_INPUT i)
{
    VS_OUTPUT Out;
    Out.Pos = mul(i.Position, MVPMatrix);
    float3 normal = normalize(mul(i.Normal.xyz, (float3x3)ModelMatrix));
#ifdef FOG
    int first = 0;
#else
    int first = ZeroOneTwoThree.x;      // always 0; EA indexes the coefficients with it in this version only
#endif
    float4 irrad = Irradiance(normal, first);
    Out.Diffuse = float4(irrad.rgb * i.Color.rgb, i.Color.a);
#ifdef FOG
    Out.Specular = float4(irrad.www * SpecularConsts.y, 0);   // the original leaves a unwritten; the pixel shader does not read it
#else
    Out.Specular = float4(irrad.www, i.Color.a);
#endif
    Out.TextureUV0 = i.TextureUV0;
#ifdef FOG
    Out.Fog = FogColor(i.Position, Out.Pos.w);
#endif
    return Out;
}
#End

#Source "VS_SIMPLE"
// Original assembly, simple (disassembled):
//     vs_1_1
//     mov a0.x, c33.x
//     dp4 oPos.x, v0, c0
//     dp4 oPos.y, v0, c1
//     dp4 oPos.z, v0, c2
//     dp4 oPos.w, v0, c3
//     mov oD0, v2
//     mov oT0, v3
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
VS_OUTPUT LitTexture2x(VS_INPUT i)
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
//     mul_x2 r0, v0, t0
//     add r0, v1, r0
//     mul r0.w, v0, t0
// Original assembly, fog (disassembled):
//     ps_1_1
//     tex t0
//     texcoord t1
//     mul_x2 r0.xyz, v0, t0
//     add r0.xyz, v1, r0
//     + mul r0.w, v0, t0
//     lrp r0.xyz, t1.w, r0, t1
sampler2D LitTexture2xSampler : register(s0);

struct PS_INPUT
{
    float4 Diffuse    : COLOR0;
    float4 Specular   : COLOR1;
    float4 TextureUV0 : TEXCOORD0;
#ifdef FOG
    float4 Fog        : TEXCOORD1;
#endif
};

float4 LitTexture2x(PS_INPUT i) : COLOR0
{
    float4 texCol = tex2D(LitTexture2xSampler, i.TextureUV0.xy);
    float4 color = float4(texCol.rgb * i.Diffuse.rgb * 2 + i.Specular.rgb, texCol.a * i.Diffuse.a);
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
sampler2D LitTexture2xSampler : register(s0);

struct PS_INPUT
{
    float4 Color      : COLOR0;
    float4 TextureUV0 : TEXCOORD0;
};

float4 LitTexture2x(PS_INPUT i) : COLOR0
{
    float4 texCol = tex2D(LitTexture2xSampler, i.TextureUV0.xy);
    float4 color = float4(texCol.rgb * i.Color.rgb * 2, texCol.a * i.Color.a);
    return color;
}
#End

#Technique "default"
#VertexShader LitTexture2x vs_1_1 source=VS
#End
#PixelShader LitTexture2x ps_1_1 source=PS
#End
#End

#Technique "fog"
#VertexShader LitTexture2x vs_1_1 source=VS FOG
#End
#PixelShader LitTexture2x ps_2_0 source=PS FOG
#End
#End

#Technique "simple"
#VertexShader LitTexture2x vs_1_1 source=VS_SIMPLE
#End
#PixelShader LitTexture2x ps_1_1 source=PS_SIMPLE
#End
#End
