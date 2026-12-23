// DepthOfField: the depth-of-field post-processing pass.
// Original: EA FIFA, hand-written assembly (the original text survives in the debug info and is kept below as
// comments); translated to HLSL here with the original profiles.
// Verified with tools\verify.py (translations): default VS, DepthOfField VS equivalent (matrix macros expanded),
// default PS same code, DepthOfField PS same outputs (checked symbolically).
//
// Techniques:
//   default       copies the screen texture
//   DepthOfField  blurs the screen by the blur amount in the second render target
// Both techniques use the same vertex shader program.
// FIFA 08 selects DepthOfField for all shaders while depth of field is on, else default.
//
// Names: the assembly originals have no names; ours follow the later games' versions of these shaders or are
// descriptive. Struct type names are ours.

#Source "VS"
// Original assembly (recovered from the debug info):
//     vs.1.1
//     dcl_position    v0
//     dcl_texcoord0   v1
//     dcl_texcoord1   v3
//     dcl_color       v2
//
//     ;m4x4 oPos, v0, c0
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
// Original assembly (recovered from the debug info):
//     ps.1.1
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
// Original assembly (recovered from the debug info):
//     ps.2.0
//     dcl_2d s0
//     dcl_2d s1
//     dcl t0
//     dcl t1
//     def c7, 0.0f, 1.0f, 0.0f, 1.0f
//     ;def c8, 0.0f, 0.0f, 0.0f, 1.0f
//     def c9, 0.2f, 0.2f, 0.2f, 0.2f
//
//     texld r0, t0, s0
//     texld r8, t1, s1
//
//     mul r8, r8, r8
//
//     mov r6, r0
//
//     mov r7, c0
//     add r1, t0, r7
//     texld r1, r1, s0
//     add r0, r0, r1
//
//     mov r7, c1
//     add r1, t0, r7
//     texld r1, r1, s0
//     add r0, r0, r1
//
//     mov r7, c2
//     add r1, t0, r7
//     texld r1, r1, s0
//     add r0, r0, r1
//
//     mov r7, c3
//     add r2, t0, r7
//     texld r2, r2, s0
//     add r0, r0, r2
//
//     mul r0, r0, c9
//
//     ; depth texture contains blend factor
//
//     lrp r1, r8.x, r0, r6
//     mov oC0, r1
//
//     ;add r7, r8, c8 ; uncomment these lines and the c8 def up top to
//     ;mov oC0, r7    ; visualize the blur factor
float4 BlurOffsets[4] : register(c0);
sampler2D ScreenSampler : register(s0);
sampler2D BlurSampler : register(s1);     // x = blur amount, written by the other shaders' DepthOfField techniques

// Blends the screen with a 5-tap blur of it, by the squared blur amount.
float4 DepthOfField(float4 ScreenCoords : TEXCOORD0, float4 TexCoord1 : TEXCOORD1) : COLOR0
{
    float4 color = tex2D(ScreenSampler, ScreenCoords.xy);
    float4 blurred = color;
    float blur = tex2D(BlurSampler, TexCoord1.xy).x;
    blurred += tex2D(ScreenSampler, ScreenCoords.xy + BlurOffsets[0].xy);
    blurred += tex2D(ScreenSampler, ScreenCoords.xy + BlurOffsets[1].xy);
    blurred += tex2D(ScreenSampler, ScreenCoords.xy + BlurOffsets[2].xy);
    blurred += tex2D(ScreenSampler, ScreenCoords.xy + BlurOffsets[3].xy);
    blurred *= 0.2;
    return lerp(color, blurred, blur * blur);
}
#End
#End
