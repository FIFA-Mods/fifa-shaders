// TextureApt: textured Apt (EA's Flash-based UI) shapes: the texture through the shape's color transform (multiply,
// then add).
// Original: EA FIFA (eaglrm.o), Direct3D 8 assembly (the text is not stored; its disassembly is kept below as
// comments); translated to HLSL here with the original profiles.
// Verified with tools\verify.py (translations): all 6 programs are equivalent: 5 same outputs (checked symbolically),
// 1 same instructions apart from order, operand order or matrix macros.
//
// Techniques (the names are ours) and their implementations; the engine takes the first one the graphics card supports:
//   0 default   1: vertex and pixel shader; 2, 4: vertex shader, fixed-function pixels; 3: vertex shader, fixed-
//               function pixels, 2 passes
// The complete states of all implementations are in shaders_full.
//
// Names: the originals have no names; ours follow the later games' versions of these shaders or are descriptive.
// Struct type names are ours.

#Source "VS"
// Original assembly, default, default_2 (disassembled):
//     vs_1_1
//     m4x4 oPos, v0, c0
//     dp4 oT0.x, v0, c7
//     dp4 oT0.y, v0, c8
//     mov r0, c4
//     mul oD0, c6, r0
//     mov oD1, c5
//     slt oD1.w, r0.w, r0.w
float4x4 MVPMatrix : register(c0);
float4 ColorMultiply : register(c4);
float4 ColorAdd : register(c5);
float4 ColorTint : register(c6);
float4 TextureRow0 : register(c7);    // texture coordinates from the position
float4 TextureRow1 : register(c8);

struct VS_INPUT
{
    float4 Position   : POSITION;
};

struct VS_OUTPUT
{
    float4 Pos        : POSITION;
    float4 Diffuse    : COLOR0;
    float4 Specular   : COLOR1;
    float2 TextureUV0 : TEXCOORD0;
};

VS_OUTPUT TextureApt(VS_INPUT i)
{
    VS_OUTPUT Out;
    Out.Pos = mul(i.Position, MVPMatrix);
    Out.TextureUV0 = float2(dot(i.Position, TextureRow0), dot(i.Position, TextureRow1));
    Out.Diffuse = ColorTint * ColorMultiply;
    Out.Specular = float4(ColorAdd.rgb, 0);
    return Out;
}
#End

#Source "VS_MULTIPLY"
// Original assembly, default_3_pass1, default_4 (disassembled):
//     vs_1_1
//     m4x4 oPos, v0, c0
//     dp4 oT0.x, v0, c7
//     dp4 oT0.y, v0, c8
//     mov r0, c4
//     mul oD0, c6, r0
float4x4 MVPMatrix : register(c0);
float4 ColorMultiply : register(c4);
float4 ColorTint : register(c6);
float4 TextureRow0 : register(c7);    // texture coordinates from the position
float4 TextureRow1 : register(c8);

struct VS_INPUT
{
    float4 Position   : POSITION;
};

struct VS_OUTPUT
{
    float4 Pos        : POSITION;
    float4 Color      : COLOR0;
    float2 TextureUV0 : TEXCOORD0;
};

VS_OUTPUT TextureApt(VS_INPUT i)
{
    VS_OUTPUT Out;
    Out.Pos = mul(i.Position, MVPMatrix);
    Out.TextureUV0 = float2(dot(i.Position, TextureRow0), dot(i.Position, TextureRow1));
    Out.Color = ColorTint * ColorMultiply;
    return Out;
}
#End

#Source "VS_ADD"
// Original assembly, default_3_pass2 (disassembled):
//     vs_1_1
//     m4x4 oPos, v0, c0
//     mov r0, c5
//     mov r0.w, c4.w
//     mul r0.w, r0.w, c6.w
//     mov oD0, r0
float4x4 MVPMatrix : register(c0);
float4 ColorMultiply : register(c4);
float4 ColorAdd : register(c5);
float4 ColorTint : register(c6);

struct VS_INPUT
{
    float4 Position   : POSITION;
};

struct VS_OUTPUT
{
    float4 Pos        : POSITION;
    float4 Color      : COLOR0;
};

VS_OUTPUT TextureApt(VS_INPUT i)
{
    VS_OUTPUT Out;
    Out.Pos = mul(i.Position, MVPMatrix);
    Out.Color = float4(ColorAdd.rgb, ColorMultiply.a * ColorTint.a);
    return Out;
}
#End

#Source "PS"
// Original assembly, default (disassembled):
//     ps_1_1
//     tex t0
//     mad r0, v0, t0, v1
sampler2D TextureAptSampler : register(s0);

float4 TextureApt(float4 Color0 : COLOR0, float4 Color1 : COLOR1, float2 TexCoord0 : TEXCOORD0) : COLOR0
{
    return Color0 * tex2D(TextureAptSampler, TexCoord0) + Color1;
}
#End

#Technique "default"
#VertexShader TextureApt vs_1_1 source=VS
#End
#PixelShader TextureApt ps_1_1 source=PS
#End
#End

#Technique "default_2"
#VertexShader TextureApt vs_1_1 source=VS
#End
// pixels: fixed function
//   stage 0: color MODULATE(TEXTURE, DIFFUSE), alpha MODULATE(TEXTURE, DIFFUSE)
//   stage 1: color ADD(CURRENT, SPECULAR), alpha DISABLE
#End

#Technique "default_3_pass1"
// state: TransparencyMethod = 1
// state: SrcBlend = SRCALPHA
// state: DstBlend = INVSRCALPHA
#VertexShader TextureApt vs_1_1 source=VS_MULTIPLY
#End
// pixels: fixed function
//   stage 0: color MODULATE(TEXTURE, DIFFUSE), alpha MODULATE(TEXTURE, DIFFUSE)
#End

#Technique "default_3_pass2"
// state: TransparencyMethod = 1
// state: SrcBlend = SRCALPHA
// state: DstBlend = ONE
#VertexShader TextureApt vs_1_1 source=VS_ADD
#End
// pixels: fixed function
//   stage 0: color SELECTARG1(DIFFUSE), alpha MODULATE(TEXTURE, DIFFUSE)
#End

#Technique "default_4"
#VertexShader TextureApt vs_1_1 source=VS_MULTIPLY
#End
// pixels: fixed function
//   stage 0: color MODULATE(TEXTURE, DIFFUSE), alpha MODULATE(TEXTURE, DIFFUSE)
#End
