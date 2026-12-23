// PitchLitMow: the pitch. The mowing stripes come from a normal map lit against the eye; the pitch texture is
// brightened at flat viewing angles.
// Original: EA FIFA (eaglrm.o), Direct3D 8 assembly (the text is not stored; its disassembly is kept below as
// comments); translated to HLSL here with the original profiles except for the fog pixel shader.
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
// The fog version leaves out the brightening at flat viewing angles.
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
//     mov oT1, v2
//     m3x3 r0, v0, c4
//     add r0.xyz, -r0, c8
//     dp3 r1.x, r0, r0
//     rsq r1.w, r1.x
//     mul r0.xyz, r0, r1.w
//     mov oD1.xyz, v1
//     mov oD1.w, r0.y
//     add r1.x, c9.w, -r0.y
//     mul r1.w, r1.x, r1.x
//     mul r1.w, r1.w, r1.x
//     mul r1.w, r1.w, r1.w
//     mul r1.w, r1.w, r1.w
//     min oD0.w, r1.w, c9.z
//     mad oD0.xyz, r0.xzyy, c8.w, c8.w
// Original assembly, fog (disassembled):
//     vs_1_1
//     m4x4 r11, v0, c0
//     mov oPos, r11
//     mov oT0, v2
//     dp4 r10.y, v0, c5
//     mad r8.w, r11.w, c10.x, c10.y
//     mul r9.y, r10.y, c13.y
//     min r9.y, r9.y, c13.x
//     mul r9, r9.y, c12
//     add r9, r9, c11
//     mov oT2.xyz, r9.xyzz
//     mul oT2.w, r9.w, r8.w
//     mov oT1, v2
//     m3x3 r0, v0, c4
//     add r0.xyz, -r0, c8
//     dp3 r1.x, r0, r0
//     rsq r1.w, r1.x
//     mul r0.xyz, r0, r1.w
//     mov oD1.xyz, v1
//     mov oD1.w, r0.y
//     add r1.x, c4.w, -r0.y
//     mul r1.w, r1.x, r1.x
//     mul r1.w, r1.w, r1.x
//     mul r1.w, r1.w, r1.w
//     mul r1.w, r1.w, r1.w
//     min oD0.w, r1.w, c4.z
//     mad oD0.xyz, r0.xzyy, c8.w, c8.w
float4x4 MVPMatrix : register(c0);
float4x4 ModelMatrix : register(c4);
float4 cameraPos : register(c8);           // w = 0.5: packs a unit vector into a color
#ifdef FOG
float4 FogParameters[4] : register(c10);   // see FogColor
#else
float4 FresnelConsts : register(c9);       // z = maximum, w = bias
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
    float4 TextureUV0 : TEXCOORD0;
    float4 TextureUV1 : TEXCOORD1;
    float4 ViewVec    : COLOR0;
    float4 Tint       : COLOR1;
#ifdef FOG
    float4 Fog        : TEXCOORD2;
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

VS_OUTPUT PitchLitMow(VS_INPUT i)
{
    VS_OUTPUT Out;
    Out.Pos = mul(i.Position, MVPMatrix);
    Out.TextureUV0 = i.TextureUV0;
    Out.TextureUV1 = i.TextureUV0;
    float3 viewVec = normalize(cameraPos.xyz - mul(i.Position.xyz, (float3x3)ModelMatrix));
    Out.Tint = float4(i.Color.rgb, viewVec.y);
#ifdef FOG
    // As in the original: these two should be FresnelConsts, but EA reads a row of the model matrix. The fog pixel shader
    // does not use the result.
    float bias = ModelMatrix._m30, highest = ModelMatrix._m20;
#else
    float bias = FresnelConsts.w, highest = FresnelConsts.z;
#endif
    float fresnel = bias - viewVec.y;
    fresnel = fresnel * fresnel * fresnel;
    fresnel = fresnel * fresnel;
    fresnel = fresnel * fresnel;                                // to the 12th power
    Out.ViewVec.a = min(fresnel, highest);
    Out.ViewVec.rgb = viewVec.xzy * cameraPos.w + cameraPos.w;  // y and z swapped: the normal map has z up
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
//     tex t1
//     dp3 r0.xyz, t1_bias, v0_bias
//     mad r0.xyz, r0, v1.w, c0.w
//     mul_x2 r0.xyz, r0, v1
//     add r1.xyz, t0, v0.w
//     mul_x2 r0.xyz, r0, r1
//     + mov r0.w, t0
// Original assembly, fog (disassembled):
//     ps_1_1
//     tex t0
//     tex t1
//     texcoord t2
//     dp3 r0.xyz, t1_bias, v0_bias
//     mad r0.xyz, r0, v1.w, c0.w
//     mul_x2 r0.xyz, r0, v1
//     mul_x2 r0.xyz, r0, t0
//     + mov r0.w, t0
//     lrp r0.xyz, t2.w, r0, t2
float4 Ambient : register(c0);         // a
sampler2D PitchLitMowSampler : register(s0);
sampler2D normalMap : register(s1);

struct PS_INPUT
{
    float4 ViewVec    : COLOR0;
    float4 Tint       : COLOR1;
    float4 TextureUV0 : TEXCOORD0;
    float4 TextureUV1 : TEXCOORD1;
#ifdef FOG
    float4 Fog        : TEXCOORD2;
#endif
};

float4 PitchLitMow(PS_INPUT i) : COLOR0
{
    float4 texCol = tex2D(PitchLitMowSampler, i.TextureUV0.xy);
    float4 normal = tex2D(normalMap, i.TextureUV1.xy);
    float stripes = dot(normal.rgb - 0.5, i.ViewVec.rgb - 0.5) * i.Tint.a + Ambient.a;
    float3 pitch = stripes * i.Tint.rgb * 2;
#ifdef FOG
    float4 color = float4(pitch * texCol.rgb * 2, texCol.a);
#else
    float4 color = float4(pitch * (texCol.rgb + i.ViewVec.a) * 2, texCol.a);
#endif
#ifdef FOG
    float4 fog = saturate(i.Fog);
    color.rgb = lerp(fog.rgb, color.rgb, fog.a);
#endif
    return color;
}
#End

#Technique "default"
#VertexShader PitchLitMow vs_1_1 source=VS
#End
#PixelShader PitchLitMow ps_1_1 source=PS
#End
#End

#Technique "fog"
#VertexShader PitchLitMow vs_1_1 source=VS FOG
#End
#PixelShader PitchLitMow ps_2_0 source=PS FOG
#End
#End

#Technique "simple"
#VertexShader PitchLitMow vs_1_1 source=VS
#End
#PixelShader PitchLitMow ps_1_1 source=PS
#End
#End
