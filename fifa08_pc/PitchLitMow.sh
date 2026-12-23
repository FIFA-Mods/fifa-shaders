// PitchLitMow: the pitch. The mowing stripes come from a normal map lit against the eye; the pitch texture is
// brightened at flat viewing angles.
// Original: EA FIFA, hand-written assembly (the original text survives in the debug info and is kept below as
// comments); translated to HLSL here with the original profiles.
// Verified with tools\verify.py (translations): default VS, default PS, DepthOfField VS, DepthOfField PS same outputs
// (checked symbolically).
//
// Techniques and macros (macro names are ours: the technique name in capitals):
//   default       -
//   DepthOfField  DEPTHOFFIELD  also passes the clip-space position on; the pixel shader writes a blur amount
//                               (thin-lens model) to a second render target
// FIFA 08 selects DepthOfField for all shaders while depth of field is on, else default.
//
// The DepthOfField pixel shader does not give the default one's picture. ps_2_0 has no _x2 modifier, and EA's
// replacement does not double the color: "mul r0, r0, v1; mul r3, r0, v1; add r0, r0, r3" gives c * v1 * (1 + v1)
// instead of c * v1 * 2 (the same again for the texture), and the first doubling is missing. Its alpha is the w of
// the texture coordinate instead of the texture's alpha.
//
// Names: the assembly originals have no names; ours follow the later games' versions of these shaders or are
// descriptive. Struct type names are ours.

#Source "VS"
// Original assembly, default technique (recovered from the debug info):
//     vs.1.1
//     dcl_position    v0
//     dcl_texcoord0   v1
//     dcl_color       v2
//
//     m4x4 oPos, v0, c0
//     mov oT0, v1 ;, c49
//     mov oT1, v1
//
//     m3x3 r0, v0, c4
//     add r0.xyz, -r0, c8
//
//     dp3 r1.x, r0, r0
//     rsq r1.w, r1.x
//     mul r0.xyz, r0, r1.w
//
//     mov oD1.xyz, v2
//     mov oD1.w, r0.y
//
//     sub r1.x, c9.w, r0.y
//     mul r1.w, r1.x, r1.x
//     mul r1.w, r1.w, r1.x
//     mul r1.w, r1.w, r1.w
//     mul r1.w, r1.w, r1.w
//     min oD0.w, r1.w, c9.z
//
//     mad oD0.xyz, r0.xzy, c8.w, c8.w
// Original assembly, DepthOfField technique (recovered from the debug info):
//     vs.1.1
//     dcl_position    v0
//     dcl_texcoord0   v1
//     dcl_color       v2
//
//     m4x4 r0, v0, c0
//     mov oPos, r0
//     mov oT2, r0
//     mov oT0, v1 ;, c49
//     mov oT1, v1
//
//     m3x3 r0, v0, c4
//     add r0.xyz, -r0, c8
//
//     dp3 r1.x, r0, r0
//     rsq r1.w, r1.x
//     mul r0.xyz, r0, r1.w
//
//     mov oD1.xyz, v2
//     mov oD1.w, r0.y
//
//     sub r1.x, c9.w, r0.y
//     mul r1.w, r1.x, r1.x
//     mul r1.w, r1.w, r1.x
//     mul r1.w, r1.w, r1.w
//     mul r1.w, r1.w, r1.w
//     min oD0.w, r1.w, c9.z
//
//     mad oD0.xyz, r0.xzy, c8.w, c8.w
float4x4 MVPMatrix : register(c0);
float4x4 ModelMatrix : register(c4);
float4 cameraPos : register(c8);      // w = 0.5: packs a unit vector into a color
float4 FresnelConsts : register(c9);  // z = maximum, w = bias

struct VS_INPUT
{
    float4 Position   : POSITION;
    float4 TextureUV0 : TEXCOORD0;
    float4 Color      : COLOR0;
};

struct VS_OUTPUT
{
    float4 Pos        : POSITION;
    float4 TextureUV0 : TEXCOORD0;
    float4 TextureUV1 : TEXCOORD1;
    float4 ViewVec    : COLOR0;
    float4 Tint       : COLOR1;
#ifdef DEPTHOFFIELD
    float4 Position   : TEXCOORD2;
#endif
};

VS_OUTPUT PitchLitMow(VS_INPUT i)
{
    VS_OUTPUT Out;
    Out.Pos = mul(i.Position, MVPMatrix);
#ifdef DEPTHOFFIELD
    Out.Position = Out.Pos;
#endif
    Out.TextureUV0 = i.TextureUV0;
    Out.TextureUV1 = i.TextureUV0;
    float3 viewVec = normalize(cameraPos.xyz - mul(i.Position.xyz, (float3x3)ModelMatrix));
    Out.Tint = float4(i.Color.rgb, viewVec.y);
    float fresnel = FresnelConsts.w - viewVec.y;
    fresnel = fresnel * fresnel * fresnel;
    fresnel = fresnel * fresnel;
    fresnel = fresnel * fresnel;                                // to the 12th power
    Out.ViewVec.a = min(fresnel, FresnelConsts.z);
    Out.ViewVec.rgb = viewVec.xzy * cameraPos.w + cameraPos.w;  // y and z swapped: the normal map has z up
    return Out;
}
#End

#Technique "default"
#VertexShader PitchLitMow vs_1_1 source=VS
#End
#PixelShader PitchLitMow ps_1_1
// Original assembly (recovered from the debug info):
//     ps.1.1
//     tex t0
//     tex t1
//
//     dp3 r0.rgb, t1_bias, v0_bias
//     mad_x2 r0.rgb, r0, v1.a, c0.a
//     mul_x2 r0.rgb, r0, v1
//
//     add r1.rgb, t0, v0.a
//     mul r0.rgb, r0, r1
//     +mov r0.a, t0
float4 Ambient : register(c0);         // a
sampler2D PitchLitMowSampler : register(s0);
sampler2D normalMap : register(s1);

float4 PitchLitMow(float4 ViewVec : COLOR0, float4 Tint : COLOR1, float4 TextureUV0 : TEXCOORD0, float4 TextureUV1 : TEXCOORD1) : COLOR0
{
    float4 texCol = tex2D(PitchLitMowSampler, TextureUV0.xy);
    float4 normal = tex2D(normalMap, TextureUV1.xy);
    float stripes = (dot(normal.rgb - 0.5, ViewVec.rgb - 0.5) * Tint.a + Ambient.a) * 2;
    float3 color = stripes * Tint.rgb * 2;
    return float4(color * (texCol.rgb + ViewVec.a), texCol.a);
}
#End
#End

#Technique "DepthOfField"
#VertexShader PitchLitMow vs_1_1 source=VS DEPTHOFFIELD
#End
#PixelShader PitchLitMow ps_2_0
// Original assembly (recovered from the debug info):
//     ps.2.0
//     dcl t0
//     dcl t1
//     dcl t2
//     dcl v0
//     dcl v1
//     dcl_2d s0
//     dcl_2d s1
//     def c2, 0.5f, 0.5f, 0.5f, 0.5f
//     def c5, 1.0f, 1.0f, 0.0f, 1.0f
//
//     texld r2, t0, s0
//     texld r3, t1, s1
//     mov r4, r3
//     sub r3, r4, c2
//     sub r5, v0, c2
//
//     dp3 r0.rgb, r3, r5
//
//     mad r0.rgb, r0, v1.a, c0.a
//     mul r0.rgb, r0, v1
//     mul r3.rgb, r0, v1
//     add r0.r, r0.r, r3.r
//     add r0.g, r0.g, r3.g
//     add r0.b, r0.b, r3.b
//
//     add r1.rgb, r2, v0.a
//     mul r0.rgb, r0, r1
//     mul r3.rgb, r0, r1
//     add r0.r, r0.r, r3.r
//     add r0.g, r0.g, r3.g
//     add r0.b, r0.b, r3.b
//
//     mov r0.a, t0.a
//     mov oC0, r0
//
//     ; calculate blend factor here
//     mov r1, c5
//     sub r1.x, c8.z, t2.z
//     mul r1.x, r1.x, c9.x
//     sub r2.x, t2.z, c8.x
//     rcp r2.x, r2.x
//     mul r1.x, r1.x, r2.x
//     abs r1.x, r1.x
//
//     mul r1.x, r1.x, c9.z
//
//     mov oC1, r1
float4 Ambient : register(c0);        // a
float4 LensConsts : register(c8);     // x = focal length, y = f-stop, z = focus distance
float4 BlurConsts : register(c9);     // x = focal length^2 / (f-stop * focus distance), z = strength
sampler2D PitchLitMowSampler : register(s0);
sampler2D normalMap : register(s1);

struct PS_INPUT
{
    float4 ViewVec    : COLOR0;
    float4 Tint       : COLOR1;
    float4 TextureUV0 : TEXCOORD0;
    float4 TextureUV1 : TEXCOORD1;
    float4 Position   : TEXCOORD2;
};

struct PS_OUTPUT
{
    float4 Color : COLOR0;
    float4 Blur  : COLOR1;
};

// Thin-lens blur amount at the distance z; the DepthOfField shader reads it from the second render target.
float BlurFactor(float z)
{
    return abs((LensConsts.z - z) * BlurConsts.x / (z - LensConsts.x)) * BlurConsts.z;
}

PS_OUTPUT PitchLitMow(PS_INPUT i)
{
    PS_OUTPUT o;
    float4 texCol = tex2D(PitchLitMowSampler, i.TextureUV0.xy);
    float4 normal = tex2D(normalMap, i.TextureUV1.xy);
    float stripes = dot(normal.rgb - 0.5, i.ViewVec.rgb - 0.5) * i.Tint.a + Ambient.a;
    float3 color = stripes * i.Tint.rgb;
    color = color + color * i.Tint.rgb;
    float3 pitch = texCol.rgb + i.ViewVec.a;
    color = color * pitch;
    color = color + color * pitch;
    o.Color = float4(color, i.TextureUV0.w);
    o.Blur = float4(BlurFactor(i.Position.z), 1, 0, 1);
    return o;
}
#End
#End
