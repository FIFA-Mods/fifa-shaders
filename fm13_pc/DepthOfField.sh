// DepthOfField: the depth-of-field post-processing pass.
// Original: EA FIFA. default VS, default PS, DepthOfField VS: hand-written assembly (the text is not stored; its
// disassembly is kept below as comments, with a blank line where the original has other lines in between); translated
// to HLSL here with the original profiles.
// DepthOfField PS: HLSL, compiled with D3DX9_37 (HLSL Shader Compiler 9.22.949.2248).
// Verified with tools\verify.py: DepthOfField PS identical instructions, constants and debug names. Translations:
// default VS equivalent (matrix macros expanded), default PS same code, DepthOfField VS equivalent (matrix macros
// expanded).
//
// Techniques:
//   default       copies the screen texture
//   DepthOfField  blurs the screen by depth (a 5-tap cross whose weight grows in front of the near and
//                 behind the far distance) and adds depth fog
// Both techniques use the same vertex shader program. In vanilla FM13 only "default" runs: the engine cannot reach the
// DepthOfField pixel shader (RECONSTRUCTION_PLAN.md 1.6). Loading this file brings that technique back.
//
// Names: the DepthOfField pixel shader's names come from its debug info (all of them, the locals included); the
// assembly originals have no names, ours follow that pixel shader. Struct type names are ours.

#Source "VS"
// Original assembly (disassembled; the text is not stored):
//     vs_1_1
//     dcl_position v0
//     dcl_texcoord v1
//     dcl_texcoord1 v3
//     dcl_color v2
//
//     mov oPos, v0
//     mov oT0, v1
//     mov oT1, v3
//     mov oD0, v2
struct VS_INPUT
{
    float4 Position     : POSITION;
    float4 ScreenCoords : TEXCOORD0;
    float4 TexCoord1    : TEXCOORD1;
    float4 Color        : COLOR0;
};

struct VS_OUTPUT
{
    float4 Pos          : POSITION;
    float4 ScreenCoords : TEXCOORD0;
    float4 TexCoord1    : TEXCOORD1;
    float4 Color        : COLOR0;
};

// The positions are already in clip space.
VS_OUTPUT DepthOfField(VS_INPUT i)
{
    VS_OUTPUT Out;
    Out.Pos = i.Position;
    Out.ScreenCoords = i.ScreenCoords;
    Out.TexCoord1 = i.TexCoord1;
    Out.Color = i.Color;
    return Out;
}
#End

#Technique "default"
#VertexShader DepthOfField vs_1_1 source=VS
#End
#PixelShader DepthOfField ps_1_1
// Original assembly (disassembled; the text is not stored):
//     ps_1_1
//     tex t0
//     mov r0, t0
sampler2D ScreenSampler : register(s0);

float4 DepthOfField(float4 ScreenCoords : TEXCOORD0) : COLOR0
{
    return tex2D(ScreenSampler, ScreenCoords.xy);
}
#End
#End

#Technique "DepthOfField"
#VertexShader DepthOfField vs_1_1 source=VS
#End
#PixelShader DepthOfField ps_2_0
sampler2D ScreenSampler : register(s0);
sampler2D DepthSampler : register(s1);

float4 NearBlurBias : register(c4);
float4 FarBlurBias : register(c5);
float4 NearBlurStrength : register(c6);
float4 FarBlurStrength : register(c7);
float4 blurStrength : register(c8);
float4 fogBias : register(c9);
float4 fogStrength : register(c10);
float4 fogColor : register(c11);
float4 visualizeLerp : register(c12);

struct PS_INPUT
{
    float4 ScreenCoords : TEXCOORD0;
};

struct PS_OUTPUT
{
    float4 Color : COLOR0;
};

PS_OUTPUT DepthOfField(PS_INPUT i)
{
    PS_OUTPUT o;
    float2 PixelCoordsRight = saturate(i.ScreenCoords.xy + float2(blurStrength.x, 0));
    float2 PixelCoordsLeft = saturate(i.ScreenCoords.xy + float2(-blurStrength.x, 0));
    float2 PixelCoordsUp = saturate(i.ScreenCoords.xy + float2(0, blurStrength.x));
    float2 PixelCoordsDown = saturate(i.ScreenCoords.xy + float2(0, -blurStrength.x));

    float3 PixelCenter = tex2D(ScreenSampler, i.ScreenCoords.xy).xyz;
    float3 PixelRight = tex2D(ScreenSampler, PixelCoordsRight).xyz;
    float3 PixelLeft = tex2D(ScreenSampler, PixelCoordsLeft).xyz;
    float3 PixelUp = tex2D(ScreenSampler, PixelCoordsUp).xyz;
    float3 PixelDown = tex2D(ScreenSampler, PixelCoordsDown).xyz;

    float3 PixelBlur = PixelRight + PixelLeft + PixelUp + PixelDown;
    float Depth = tex2D(DepthSampler, i.ScreenCoords.xy).x;
    float FogAmount = saturate(Depth + fogBias.x) * fogStrength.x;
    float BlurAmount = saturate(saturate(NearBlurBias.x - Depth) * NearBlurStrength.x
                              + saturate(Depth - FarBlurBias.x) * FarBlurStrength.x);

    // the center and its four neighbours, the neighbours weighted by BlurAmount
    float3 OutColor = (PixelCenter + BlurAmount * PixelBlur) / (BlurAmount * 4 + 1);
    OutColor += FogAmount * fogColor.rgb;

    // visualizeLerp = 1 shows the blur amount instead of the image
    o.Color.rgb = lerp(OutColor, BlurAmount, visualizeLerp.x);
    o.Color.a = 1;
    return o;
}
#End
#End
