// ClipTextureNodepthwriteSky: the sky dome; textured and vertex-colored (color doubled), no depth writes. Its
// DepthOfField technique writes a constant far depth (1) into the second render target.
// Original: EA FIFA. default VS/PS and DepthOfField VS: hand-written assembly (the original text survives in the debug
// info and is kept below as comments); translated to HLSL here with the original profiles.
// DepthOfField PS: HLSL, compiled with D3DX9_30 (D3DX9 Shader Compiler 9.12.589).
// Verified with tools\verify.py: DepthOfField PS identical instructions, constants and debug names. Translations:
// default VS equivalent (matrix macro expanded), default PS equivalent (operand order / co-issue), DepthOfField VS
// same instructions, reordered.
//
// Techniques and macros (macro names are ours: the technique name in capitals):
//   default       -
//   DepthOfField  DEPTHOFFIELD  also passes the clip-space position on (TEXCOORD7)
// In FIFA 09 this DepthOfField pixel shader never runs: the engine looks for the 0xDEADBEEF separator between the
// pixel shaders, which is missing here, and ends up at the next one in memory, the DepthOfField pixel shader of
// ClipTextureNodepthwriteWithAlpha. The sky then writes its real distance instead of the constant far depth. (FM13
// looks for 0x0000FFFF and finds the right one.)
//
// Names: the DepthOfField PS names come from its debug info (ClipTextureNodepthwriteSkySampler, Color, TextureUV0,
// Position, o); the assembly originals have no names, so the others are ours, following that PS (MVPMatrix as in the
// other shaders).

#Source "VS"
// Original assembly, default technique (recovered from the debug info):
//     vs.1.1
//     dcl_position v0
//     dcl_color v1
//     dcl_texcoord v2
//
//     m4x4 oPos, v0, c0
//     mov oD0, v1
//     mov oT0, v2
// Original assembly, DepthOfField technique (recovered from the debug info):
//     vs.1.1
//     dcl_position v0
//     dcl_color v1
//     dcl_texcoord v2
//
//     m4x4 r0, v0, c0
//     mov oPos, r0
//     mov oD0, v1
//     mov oT0, v2
//     mov oT7, r0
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
#ifdef DEPTHOFFIELD
    float4 Position   : TEXCOORD7;
#endif
};

VS_OUTPUT ClipTextureNodepthwriteSky(VS_INPUT i)
{
    VS_OUTPUT Out;
    Out.Pos = mul(i.Position, MVPMatrix);
    Out.Color = i.Color;
    Out.TextureUV0 = i.TextureUV0;
#ifdef DEPTHOFFIELD
    Out.Position = Out.Pos;
#endif
    return Out;
}
#End

#Technique "default"
#VertexShader ClipTextureNodepthwriteSky vs_1_1 source=VS
#End
#PixelShader ClipTextureNodepthwriteSky ps_1_1
// Original assembly (recovered from the debug info):
//     ps.1.1
//     tex t0
//     // result goes in output color
//     mul_x2 r0.rgb, v0, t0
//     mul r0.a, v0, t0
sampler2D ClipTextureNodepthwriteSkySampler : register(s0);

float4 ClipTextureNodepthwriteSky(float4 Color : COLOR0, float4 TextureUV0 : TEXCOORD0) : COLOR0
{
    float4 texCol = tex2D(ClipTextureNodepthwriteSkySampler, TextureUV0.xy);
    return float4(Color.rgb * texCol.rgb * 2, Color.a * texCol.a);
}
#End
#End

#Technique "DepthOfField"
#VertexShader ClipTextureNodepthwriteSky vs_1_1 source=VS DEPTHOFFIELD
#End
#PixelShader ClipTextureNodepthwriteSky ps_2_0
sampler2D ClipTextureNodepthwriteSkySampler : register(s0);

struct PS_INPUT
{
    float4 Color      : COLOR0;
    float4 TextureUV0 : TEXCOORD0;
    float3 Position   : TEXCOORD7;
};

struct PS_OUTPUT
{
    float4 Color : COLOR0;
    float4 Depth : COLOR1;
};

PS_OUTPUT ClipTextureNodepthwriteSky(PS_INPUT i)
{
    PS_OUTPUT o;
    o.Color = tex2D(ClipTextureNodepthwriteSkySampler, i.TextureUV0.xy) * i.Color * 2;
    o.Depth = float4(1, 0, 0, 1);
    return o;
}
#End
#End
