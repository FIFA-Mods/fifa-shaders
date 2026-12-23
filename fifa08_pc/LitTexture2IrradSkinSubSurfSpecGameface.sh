// LitTexture2IrradSkinSubSurfSpecGameface: skinned player face ("game face"), texture only, despite the name (the
// vertex color is passed on but not used).
// Original: EA FIFA, hand-written assembly (the original text survives in the debug info and is kept below as
// comments); translated to HLSL here with the original profiles.
// Verified with tools\verify.py (translations): default VS, DepthOfField VS, DepthOfField PS same outputs (checked
// symbolically), default PS same code.
//
// Techniques and macros (macro names are ours: the technique name in capitals):
//   default       -
//   DepthOfField  DEPTHOFFIELD  also passes the clip-space position on; the pixel shader writes a blur amount
//                               (thin-lens model) to a second render target
// FIFA 08 selects DepthOfField for all shaders while depth of field is on, else default.
//
// The DepthOfField pixel shader defines c8 as 0 in the shader, which hides the engine's lens constants, so its blur
// amount does not depend on the distance. The meaning of the scale in c48 is not known.
//
// Names: the assembly originals have no names; ours follow the later games' versions of these shaders or are
// descriptive. Struct type names are ours.

#Source "VS"
// Original assembly, default technique (recovered from the debug info):
//     vs.1.1
//     dcl_position v0
//     dcl_color v1
//     dcl_texcoord v2
//     dcl_blendindices v5
//
//     mov r8.x,   v5.x
//     add r8.x,   r8.x, v5.x
//     add r8.x,   r8.x, v5.x
//
//     mov a0.x, r8.x
//
//     dp4 r8.x, v0, c[a0.x+50]
//     dp4 r8.y, v0, c[a0.x+51]
//     dp4 r8.z, v0, c[a0.x+52]
//     mov r8.w, v0.w
//
//     dp4 oPos.x, r8, c0
//     dp4 oPos.y, r8, c1
//     dp4 oPos.z, r8, c2
//     dp4 oPos.w, r8, c3
//     mov oD0, v1
//     mov oT0, v2
// Original assembly, DepthOfField technique (recovered from the debug info):
//     vs.1.1
//     dcl_position v0
//     dcl_color v1
//     dcl_texcoord v2
//     dcl_blendindices v5
//
//     mov r8.x,   v5.x
//     add r8.x,   r8.x, v5.x
//     add r8.x,   r8.x, v5.x
//
//     mov a0.x, r8.x
//
//     dp4 r8.x, v0, c[a0.x+50]
//     dp4 r8.y, v0, c[a0.x+51]
//     dp4 r8.z, v0, c[a0.x+52]
//     mov r8.w, v0.w
//
//     dp4 r0.x, r8, c0
//     dp4 r0.y, r8, c1
//     dp4 r0.z, r8, c2
//     dp4 r0.w, r8, c3
//     mov oPos, r0
//
//     mov oD0, v1
//     mov oT0, v2
//
//     mul r0, r0, c48
//     mov oT1, r0
float4x4 MVPMatrix : register(c0);
#ifdef DEPTHOFFIELD
float4 PositionScale : register(c48);
#endif
float4 BlendMatrices[208] : register(c50);  // 3 rows (float3x4) per bone

struct VS_INPUT
{
    float4 Position   : POSITION;
    int4   BlendIndex : BLENDINDICES;
    float4 Color      : COLOR0;
    float4 TextureUV0 : TEXCOORD0;
};

struct VS_OUTPUT
{
    float4 Pos        : POSITION;
    float4 Color      : COLOR0;
    float4 TextureUV0 : TEXCOORD0;
#ifdef DEPTHOFFIELD
    float4 Position   : TEXCOORD1;
#endif
};

// One bone per vertex.
float4 SkinPosition(float4 position, int index)
{
    float4 skinned;
    skinned.x = dot(position, BlendMatrices[index * 3 + 0]);
    skinned.y = dot(position, BlendMatrices[index * 3 + 1]);
    skinned.z = dot(position, BlendMatrices[index * 3 + 2]);
    skinned.w = position.w;
    return skinned;
}

VS_OUTPUT LitTexture2IrradSkinSubSurfSpecGameface(VS_INPUT i)
{
    VS_OUTPUT Out;
    float4 position = SkinPosition(i.Position, i.BlendIndex.x);
    Out.Pos = mul(position, MVPMatrix);
#ifdef DEPTHOFFIELD
    Out.Position = Out.Pos * PositionScale;
#endif
    Out.Color = i.Color;
    Out.TextureUV0 = i.TextureUV0;
    return Out;
}
#End

#Technique "default"
#VertexShader LitTexture2IrradSkinSubSurfSpecGameface vs_1_1 source=VS
#End
#PixelShader LitTexture2IrradSkinSubSurfSpecGameface ps_1_1
// Original assembly (recovered from the debug info):
//     ps.1.1
//     tex t0
//     mov r0, t0
sampler2D LitTexture2IrradSkinSubSurfSpecGamefaceSampler : register(s0);

float4 LitTexture2IrradSkinSubSurfSpecGameface(float4 TextureUV0 : TEXCOORD0) : COLOR0
{
    return tex2D(LitTexture2IrradSkinSubSurfSpecGamefaceSampler, TextureUV0.xy);
}
#End
#End

#Technique "DepthOfField"
#VertexShader LitTexture2IrradSkinSubSurfSpecGameface vs_1_1 source=VS DEPTHOFFIELD
#End
#PixelShader LitTexture2IrradSkinSubSurfSpecGameface ps_2_0
// Original assembly (recovered from the debug info):
//     ps.2.0
//     dcl t0
//     dcl t1
//     dcl_2d s0
//     def c5, 1.0f, 1.0f, 0.0f, 1.0f
//     def c8, 0.0f, 0.0f, 0.0f, 1.0f
//
//     texld r0, t0, s0
//     mov oC0, r0
//
//     ; calculate blend factor here
//     mov r1, c5
//     sub r1.x, c8.z, t1.z
//     mul r1.x, r1.x, c9.x
//     sub r2.x, t1.z, c8.x
//     rcp r2.x, r2.x
//     mul r1.x, r1.x, r2.x
//     abs r1.x, r1.x
//
//     mul r1.x, r1.x, c9.z
//
//     mov oC1, r1
static const float4 LensConsts = float4(0, 0, 0, 1);   // the engine's c8 is overridden: see below
float4 BlurConsts : register(c9);     // x = focal length^2 / (f-stop * focus distance), z = strength
sampler2D LitTexture2IrradSkinSubSurfSpecGamefaceSampler : register(s0);

struct PS_INPUT
{
    float4 TextureUV0 : TEXCOORD0;
    float4 Position   : TEXCOORD1;
};

struct PS_OUTPUT
{
    float4 Color : COLOR0;
    float4 Blur  : COLOR1;
};

// Thin-lens blur amount at the distance z; the DepthOfField shader reads it from the second render target.
// With LensConsts = 0 this is BlurConsts.x * BlurConsts.z at any distance.
float BlurFactor(float z)
{
    return abs((LensConsts.z - z) * BlurConsts.x / (z - LensConsts.x)) * BlurConsts.z;
}

PS_OUTPUT LitTexture2IrradSkinSubSurfSpecGameface(PS_INPUT i)
{
    PS_OUTPUT o;
    o.Color = tex2D(LitTexture2IrradSkinSubSurfSpecGamefaceSampler, i.TextureUV0.xy);
    o.Blur = float4(BlurFactor(i.Position.z), 1, 0, 1);
    return o;
}
#End
#End
