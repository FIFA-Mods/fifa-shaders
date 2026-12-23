// LitTextureIrradEnvmap_Skin: despite the name, a depth pass for skinned meshes. The color output is constant red;
// the second render target gets the depth (distance / 15000), as in the DepthOfField/highwithz techniques.
// Original: EA FIFA, HLSL, compiled with D3DX9_37 (HLSL Shader Compiler 9.22.949.2248).
// Verified with tools\verify.py: identical instructions, constants and debug names.
//
// Names come from the original debug info, except: SkinPosition, SkinNormal (not stored) and the struct type names
// VS_INPUT, VS_OUTPUT, PS_INPUT, PS_OUTPUT (type names are not stored either).
#Technique "default"
#VertexShader LitTextureIrradEnvmap_Skin vs_2_0
float4x4 MVPMatrix : register(c0);
float4x4 ModelMatrix : register(c4);
float4 BlendMatrices[208] : register(c50);  // 3 rows (float3x4) per bone

struct VS_INPUT
{
    float3 Position     : POSITION;
    int4   BlendIndex   : BLENDINDICES;
    float3 BlendWeights : BLENDWEIGHT;
    float3 Normal       : NORMAL;
    float4 Color        : COLOR0;
    float2 TexCoord0    : TEXCOORD0;
};

struct VS_OUTPUT
{
    float4 Pos       : POSITION;
    float2 TexCoord0 : TEXCOORD0;
    float3 Normal    : TEXCOORD3;
    float  Depth     : TEXCOORD7;
    float4 Color0    : COLOR0;
    float4 Color1    : COLOR1;
};

float4 SkinPosition(float3 position, int index)
{
    float4 worldPos;
    worldPos.x = dot(position, BlendMatrices[index * 3 + 0].xyz) + BlendMatrices[index * 3 + 0].w;
    worldPos.y = dot(position, BlendMatrices[index * 3 + 1].xyz) + BlendMatrices[index * 3 + 1].w;
    worldPos.z = dot(position, BlendMatrices[index * 3 + 2].xyz) + BlendMatrices[index * 3 + 2].w;
    worldPos.w = 1.0;
    return worldPos;
}

float3 SkinNormal(float3 normal, int index)
{
    float3 n;
    n.x = dot(normal, BlendMatrices[index * 3 + 0].xyz);
    n.y = dot(normal, BlendMatrices[index * 3 + 1].xyz);
    n.z = dot(normal, BlendMatrices[index * 3 + 2].xyz);
    return n;
}

float4 GpuSkinPosition(float3 position, int4 index, float3 weights)
{
    return SkinPosition(position, index.x) * weights.x
         + SkinPosition(position, index.y) * weights.y
         + SkinPosition(position, index.z) * weights.z;
}

// As in the original: all three terms use bone index.x, so normals follow only the first bone.
float3 GpuSkinNormal(float3 normal, int4 index, float3 weights)
{
    return SkinNormal(normal, index.x) * weights.x
         + SkinNormal(normal, index.x) * weights.y
         + SkinNormal(normal, index.x) * weights.z;
}

VS_OUTPUT LitTextureIrradEnvmap_Skin(VS_INPUT i)
{
    VS_OUTPUT Out = (VS_OUTPUT)0;
    Out.Pos = mul(GpuSkinPosition(i.Position, i.BlendIndex, i.BlendWeights), MVPMatrix);
    Out.Normal = mul(GpuSkinNormal(i.Normal, i.BlendIndex, i.BlendWeights), (float3x3)ModelMatrix);
    Out.TexCoord0 = i.TexCoord0;
    Out.Depth = length(Out.Pos) / 15000.0;
    return Out;
}
#End
#PixelShader LitTextureIrradEnvmap_Skin ps_2_0
struct PS_INPUT
{
    float2 Tex0   : TEXCOORD0;
    float3 Normal : TEXCOORD3;
    float  Depth  : TEXCOORD7;
    float4 Col0   : COLOR0;
};

struct PS_OUTPUT
{
    float4 Color : COLOR0;
    float4 Depth : COLOR1;
};

PS_OUTPUT LitTextureIrradEnvmap_Skin(PS_INPUT i)
{
    PS_OUTPUT o;
    o.Color = float4(1, 0, 0, 1);
    o.Depth = float4(i.Depth, 0, 0, 1);
    return o;
}
#End
#End
