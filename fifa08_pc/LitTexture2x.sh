// LitTexture2x: textured geometry lit per vertex by the irradiance (color doubled, plus specular).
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
// The DepthOfField pixel shader leaves the specular color out.
//
// Names: the assembly originals have no names; ours follow the later games' versions of these shaders or are
// descriptive. Struct type names are ours.

#Source "VS"
// Original assembly, default technique (recovered from the debug info):
//     vs.1.1
//     dcl_position    v0
//     dcl_normal      v1
//     dcl_color       v2
//     dcl_texcoord    v3
//
//     mov a0.x, c25.x
//
//     dp4 oPos.x, v0, c0
//     dp4 oPos.y, v0, c1
//     dp4 oPos.z, v0, c2
//     dp4 oPos.w, v0, c3
//
//     dp3 r0.x, v1, c4
//     dp3 r0.y, v1, c5
//     dp3 r0.z, v1, c6
//
//     dp3 r0.w, r0, r0
//     rsq r0.w, r0.w
//     mul r0, r0, r0.w
//
//     mul r3, r0, r0
//     mul r4.yz, r0.yz, r0.x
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
//
//     mul oD0, r7, v2
//     mov oD0.w, v2.w
//     mov oD1, r7.w
//     mov oD1.w, v2.w
//     mov oT0, v3
// Original assembly, DepthOfField technique (recovered from the debug info):
//     vs.1.1
//     dcl_position    v0
//     dcl_normal      v1
//     dcl_color       v2
//     dcl_texcoord    v3
//
//     mov a0.x, c25.x
//
//     dp4 r0.x, v0, c0
//     dp4 r0.y, v0, c1
//     dp4 r0.z, v0, c2
//     dp4 r0.w, v0, c3
//     mov oPos, r0
//     mov oT1, r0
//
//     dp3 r0.x, v1, c4
//     dp3 r0.y, v1, c5
//     dp3 r0.z, v1, c6
//
//     dp3 r0.w, r0, r0
//     rsq r0.w, r0.w
//     mul r0, r0, r0.w
//
//     mul r3, r0, r0
//     mul r4.yz, r0.yz, r0.x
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
//
//     mul oD0, r7, v2
//     mov oD0.w, v2.w
//     mov oD1, r7.w
//     mov oD1.w, v2.w
//     mov oT0, v3
float4x4 MVPMatrix : register(c0);
float4x4 ModelMatrix : register(c4);
float4 IrradBlock[10] : register(c16);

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
#ifdef DEPTHOFFIELD
    float4 Position   : TEXCOORD1;
#endif
};

// Irradiance for a unit normal: a quadratic polynomial in the normal (second-order spherical harmonics) with
// the 10 coefficients in IrradBlock; rgb = diffuse light, w = specular level.
// As in the original, the n.x * n.y term is missing: IrradBlock[4] gets n.x * n.z, like IrradBlock[5]. The assembly
// computes the products with "mul r4.yz, r0.yz, r0.x", meaning r4.y = n.y * n.x and r4.z = n.z * n.x, but a short
// source swizzle repeats its last component (.yz is .yzzz), so both get n.z * n.x.
float4 Irradiance(float3 n)
{
    return IrradBlock[0]
         + IrradBlock[1] * (n.x * n.x) + IrradBlock[2] * (n.y * n.y) + IrradBlock[3] * (n.z * n.z)
         + IrradBlock[4] * (n.x * n.z) + IrradBlock[5] * (n.x * n.z) + IrradBlock[6] * (n.y * n.z)
         + IrradBlock[7] * n.x + IrradBlock[8] * n.y + IrradBlock[9] * n.z;
}

// The assembly also loads the address register a0 from a constant and never uses it; HLSL cannot express that.
VS_OUTPUT LitTexture2x(VS_INPUT i)
{
    VS_OUTPUT Out;
    Out.Pos = mul(i.Position, MVPMatrix);
#ifdef DEPTHOFFIELD
    Out.Position = Out.Pos;
#endif
    float3 normal = normalize(mul(i.Normal.xyz, (float3x3)ModelMatrix));
    float4 irrad = Irradiance(normal);
    Out.Diffuse = float4(irrad.rgb * i.Color.rgb, i.Color.a);
    Out.Specular = float4(irrad.www, i.Color.a);
    Out.TextureUV0 = i.TextureUV0;
    return Out;
}
#End

#Technique "default"
#VertexShader LitTexture2x vs_1_1 source=VS
#End
#PixelShader LitTexture2x ps_1_1
// Original assembly (recovered from the debug info):
//     ps.1.1
//
//     tex t0
//
//     // result goes in output color
//     mul_x2 r0, v0, t0
//     add r0, v1, r0
//     mul r0.a, v0, t0
sampler2D LitTexture2xSampler : register(s0);

float4 LitTexture2x(float4 Diffuse : COLOR0, float4 Specular : COLOR1, float4 TextureUV0 : TEXCOORD0) : COLOR0
{
    float4 texCol = tex2D(LitTexture2xSampler, TextureUV0.xy);
    return float4(Diffuse.rgb * texCol.rgb * 2 + Specular.rgb, Diffuse.a * texCol.a);
}
#End
#End

#Technique "DepthOfField"
#VertexShader LitTexture2x vs_1_1 source=VS DEPTHOFFIELD
#End
#PixelShader LitTexture2x ps_2_0
// Original assembly (recovered from the debug info):
//     ps.2.0
//     dcl v0
//     dcl t0
//     dcl t1
//     dcl_2d s0
//     def c5, 1.0f, 1.0f, 0.0f, 1.0f
//     def c7, 0.0f, 0.0f, 0.0f, 1.0f
//
//     texld r0, t0, s0
//     mul r1, r0, v0
//     add r1, r1, r1
//     mul r1.a, r0.a, v0.a
//     mov oC0, r1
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
float4 LensConsts : register(c8);     // x = focal length, y = f-stop, z = focus distance
float4 BlurConsts : register(c9);     // x = focal length^2 / (f-stop * focus distance), z = strength
sampler2D LitTexture2xSampler : register(s0);

struct PS_INPUT
{
    float4 Color      : COLOR0;
    float4 TextureUV0 : TEXCOORD0;
    float4 Position   : TEXCOORD1;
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

PS_OUTPUT LitTexture2x(PS_INPUT i)
{
    PS_OUTPUT o;
    float4 texCol = tex2D(LitTexture2xSampler, i.TextureUV0.xy);
    o.Color = float4(texCol.rgb * i.Color.rgb * 2, texCol.a * i.Color.a);
    o.Blur = float4(BlurFactor(i.Position.z), 1, 0, 1);
    return o;
}
#End
#End
