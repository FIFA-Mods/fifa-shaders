// ClipTextureNodepthwrite: textured, vertex-colored geometry drawn without depth writes (color doubled, alpha kept).
// The ShadowRender technique draws the same geometry into the shadow pass: heights are clamped to 2 and the alpha
// fades outside the pitch rectangle (PITCH_X x PITCH_Z, derived from disAndEndShadow).
// Original: EA FIFA, HLSL, compiled with D3DX9_37 (HLSL Shader Compiler 9.22.949.2248).
// Verified with tools\verify.py: all 10 blobs (5 techniques x VS/PS) have identical instructions, constants and debug
// variable names. Statement order follows the original; exact line positions are not reproduced.
//
// Techniques and macros (macro names are ours: the technique name in capitals):
//   default       -             source VS + PS
//   highwithz     HIGHWITHZ     also writes depth (distance / 15000) to a second render target
//   ShadowRender  SHADOWRENDER  source VS + PS_SHADOW
//   medium        MEDIUM        same code as default
//   low           LOW           same code as default (the engine's mis-split never reached this vertex shader)
// FIFA 09 selects ShadowRender for the shadow pass; the others as in the player shaders: each frame default, medium
// or low by the shader quality setting, and highwithz instead of default while depth of field is on. To split the
// vertex shaders, the engine looks for the DWORD 0x0000FFFF, which also occurs in ShadowRender's debug data. So it
// finds no valid medium vertex shader and falls back to default, and for low it takes the medium vertex shader; all
// of these are the same code.
//
// Names come from the original debug info, except the struct type names VS_INPUT, VS_OUTPUT, PS_INPUT, PS_OUTPUT.

#Source "VS"
float4x4 MVPMatrix : register(c0);

struct VS_INPUT
{
    float3 Position  : POSITION;
    float4 Color     : COLOR0;
    float2 TexCoord0 : TEXCOORD0;
};

struct VS_OUTPUT
{
    float4 Pos          : POSITION;
    float4 Color0       : COLOR0;
    float2 diffuseCoord : TEXCOORD0;
    float4 Position     : TEXCOORD1;
#ifdef HIGHWITHZ
    float  Depth        : TEXCOORD7;
#endif
};

VS_OUTPUT ClipTextureNodepthwrite(VS_INPUT i)
{
    VS_OUTPUT Out;
    Out.Position = float4(i.Position, 1);
#ifdef SHADOWRENDER
    float positionY = min(i.Position.y, 2);
    Out.Pos = mul(float4(i.Position.x, positionY, i.Position.z, 1), MVPMatrix);
#else
    Out.Pos = mul(float4(i.Position, 1), MVPMatrix);
#endif
    Out.Color0 = i.Color;
    Out.diffuseCoord = i.TexCoord0;
#ifdef HIGHWITHZ
    Out.Depth = length(Out.Pos) / 15000.0;
#endif
    return Out;
}
#End

#Source "PS"
sampler2D diffuseTexture : register(s0);

struct PS_INPUT
{
    float4 Color0       : COLOR0;
    float2 diffuseCoord : TEXCOORD0;
    float4 Position     : TEXCOORD1;
#ifdef HIGHWITHZ
    float  Depth        : TEXCOORD7;
#endif
};

struct PS_OUTPUT
{
    float4 Color : COLOR0;
#ifdef HIGHWITHZ
    float4 Depth : COLOR1;
#endif
};

PS_OUTPUT ClipTextureNodepthwrite(PS_INPUT i)
{
    PS_OUTPUT Out;
    float4 diffuseCol = tex2D(diffuseTexture, i.diffuseCoord);
    diffuseCol *= i.Color0;
    Out.Color = float4(diffuseCol.rgb * 2, diffuseCol.a);
#ifdef HIGHWITHZ
    Out.Depth = i.Depth;
#endif
    return Out;
}
#End

#Source "PS_SHADOW"
float4 disAndEndShadow : register(c23);   // blends between two pitch sizes (x, y) and scales the fade (y)
sampler2D diffuseTexture : register(s0);

struct PS_INPUT
{
    float4 Color0       : COLOR0;
    float2 diffuseCoord : TEXCOORD0;
    float4 Position     : TEXCOORD1;
};

struct PS_OUTPUT
{
    float4 Color : COLOR0;
};

PS_OUTPUT ClipTextureNodepthwrite(PS_INPUT i)
{
    PS_OUTPUT o;
    float4 diffuseCol = tex2D(diffuseTexture, i.diffuseCoord);
    diffuseCol *= i.Color0;
    diffuseCol.rgb *= 2;
    float PITCH_X = disAndEndShadow.x * 2055 + disAndEndShadow.y * 2054.85;
    float PITCH_Z = disAndEndShadow.x * 3055 + disAndEndShadow.y * 3054.85;

    // distance outside the pitch rectangle (0 inside)
    float alpha = min(-PITCH_X, i.Position.x) + max(PITCH_X, i.Position.x)
                + min(-PITCH_Z, i.Position.z) + max(PITCH_Z, i.Position.z);
    float result = min(abs(alpha), diffuseCol.a);

    float temp = ((result >= diffuseCol.a) - 1) * -1;    // 1 where result < alpha
    temp = temp * (1 - result);

    o.Color.rgb = diffuseCol.rgb;
    o.Color.a = disAndEndShadow.x * result + diffuseCol.a * (temp * disAndEndShadow.y);
    return o;
}
#End

#Technique "default"
#VertexShader ClipTextureNodepthwrite vs_2_0 source=VS
#End
#PixelShader ClipTextureNodepthwrite ps_2_0 source=PS
#End
#End

#Technique "highwithz"
#VertexShader ClipTextureNodepthwrite vs_2_0 source=VS HIGHWITHZ
#End
#PixelShader ClipTextureNodepthwrite ps_2_0 source=PS HIGHWITHZ
#End
#End

#Technique "ShadowRender"
#VertexShader ClipTextureNodepthwrite vs_2_0 source=VS SHADOWRENDER
#End
#PixelShader ClipTextureNodepthwrite ps_2_0 source=PS_SHADOW SHADOWRENDER
#End
#End

#Technique "medium"
#VertexShader ClipTextureNodepthwrite vs_2_0 source=VS MEDIUM
#End
#PixelShader ClipTextureNodepthwrite ps_2_0 source=PS MEDIUM
#End
#End

#Technique "low"
#VertexShader ClipTextureNodepthwrite vs_2_0 source=VS LOW
#End
#PixelShader ClipTextureNodepthwrite ps_2_0 source=PS LOW
#End
#End
