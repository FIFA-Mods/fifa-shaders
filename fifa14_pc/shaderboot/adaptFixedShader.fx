// adaptFixedShader.fx
// build: fxc /T fx_2_0 /Op /Gec (9.29.952.3111) - output is byte-identical to the FIFA 14 .fxo

#define DEFAULT_SAMPLER_STATES BorderColor = 0; MipMapLodBias = 0; MaxMipLevel = 0; MaxAnisotropy = 1;

string MatrixOrder = "gl";
string Convention = "tiburon";
string MaterialSemantic = "yes";
float4x4 World : xform_world;
float4x4 View : xform_camera;
float4x4 Projection : xform_camera;
float nv3dApparentDepth : global = 1e+03f;
float4 customColorPri : recolor_filter = { 1.0f, 0.0f, 0.0f, 1.0f };
float4 customColorSec : recolor_filter = { 0.0f, 1.0f, 0.0f, 1.0f };
float4 customColorTer : recolor_filter = { 0.0f, 0.0f, 1.0f, 1.0f };

texture texture0 : MATERIAL;
sampler2D sampler0 : MATERIAL : register(s0) < string Texture = "texture0"; > = sampler_state
{
    DEFAULT_SAMPLER_STATES
    Texture = <texture0>;
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = Linear;
    AddressU = Clamp;
    AddressV = Clamp;
};

struct VS_INPUT
{
    float4 position : POSITION;
    float4 uv : TEXCOORD0; // x = -65536: no texture
    float4 color : COLOR0;
    float4 colorMul : COLOR1;
};

struct VS_OUTPUT
{
    float4 position : POSITION;
    float4 uv : TEXCOORD0; // z <= 0: red channel of the texture = alpha, colour is white, w = 1 with, 0 without texture
    float4 color : TEXCOORD1;
    float4 colorMul : TEXCOORD2;
    float w : TEXCOORD3; // the other outputs are divided by it
};

float4 transform(float3 position)
{
    float3 pos = mul(World, float4(position, 1.0f)).xyz;
    pos = mul(View, float4(pos, 1.0f)).xyz;
    return mul(Projection, float4(pos, 1.0f));
}

VS_OUTPUT vs_main(VS_INPUT IN)
{
    VS_OUTPUT OUT;
    float4 pos = transform(IN.position.xyz);
    float textured = IN.uv.x != -65536.0f;
    float2 uv = IN.uv.x == -65536.0f ? 0.0f : IN.uv.xy;
    float4 color = IN.color;
    float4 colorMul = IN.colorMul;
    float w = 1.0f;

    // moves the vertex to the depth nv3dApparentDepth (stereo 3D), 0 = off
    if (pos.w != 0.0f && nv3dApparentDepth != 0.0f)
    {
        float scale = nv3dApparentDepth / pos.w;
        pos = float4(pos.xyz * scale, nv3dApparentDepth);
        color *= scale;
        colorMul *= scale;
        uv *= scale;
        w = scale;
    }
    OUT.position = pos;
    OUT.uv = float4(uv, IN.position.w, textured);
    OUT.color = color;
    OUT.colorMul = colorMul;
    OUT.w = w;
    return OUT;
}

float4 ps_main(VS_OUTPUT IN) : COLOR
{
    float4 color = tex2D(sampler0, IN.uv.xy / IN.w);
    if (IN.uv.z <= 0.0f)
        color = float4(1.0f, 1.0f, 1.0f, color.x);
    color = lerp(1.0f, color, IN.uv.w);
    return color * (IN.colorMul / IN.w) + IN.color / IN.w;
}

float4 ps_recolour(VS_OUTPUT IN) : COLOR
{
    float4 color = tex2D(sampler0, IN.uv.xy / IN.w);
    if (IN.uv.z <= 0.0f)
        color = float4(1.0f, 1.0f, 1.0f, color.x);
    // masks for the three custom colours
    color.xyz = mul(color.xyz, float3x3(customColorPri.xyz, customColorSec.xyz, customColorTer.xyz));
    color = lerp(1.0f, color, IN.uv.w);
    return color * (IN.colorMul / IN.w) + IN.color / IN.w;
}

technique tec0
{
    pass P0
    {
        VertexShader = compile vs_3_0 vs_main();
        PixelShader = compile ps_3_0 ps_main();
    }
}
technique tec_recolour
{
    pass P0
    {
        VertexShader = compile vs_3_0 vs_main();
        PixelShader = compile ps_3_0 ps_recolour();
    }
}
