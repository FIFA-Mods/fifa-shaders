// adaptYuvDoubleWideShader.fx
// build: fxc /T fx_2_0 /Op /Gec (9.29.952.3111) - output is byte-identical to the FIFA 14 .fxo

#define DEFAULT_SAMPLER_STATES BorderColor = 0; MipMapLodBias = 0; MaxMipLevel = 0; MaxAnisotropy = 1;

string MatrixOrder = "gl";
string Convention = "tiburon";
string MaterialSemantic = "yes";
float4x4 World : xform_world;
float4x4 View : xform_camera;
float4x4 Projection : xform_camera;
float nv3dApparentDepth : global = 1e+03f;
string TangentSpace = "yes";

texture texture0 : MATERIAL;
sampler2D sampler0 : MATERIAL < string Texture = "texture0"; > = sampler_state
{
    DEFAULT_SAMPLER_STATES
    Texture = <texture0>;
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = Linear;
    AddressU = Wrap;
    AddressV = Wrap;
};

texture texture1 : MATERIAL;
sampler2D sampler1 : MATERIAL < string Texture = "texture1"; > = sampler_state
{
    DEFAULT_SAMPLER_STATES
    Texture = <texture1>;
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = Linear;
    AddressU = Wrap;
    AddressV = Wrap;
};

texture texture2 : MATERIAL;
sampler2D sampler2 : MATERIAL < string Texture = "texture2"; > = sampler_state
{
    DEFAULT_SAMPLER_STATES
    Texture = <texture2>;
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = Linear;
    AddressU = Wrap;
    AddressV = Wrap;
};

struct VS_INPUT
{
    float4 position : POSITION;
    float4 uv : TEXCOORD0;
};

struct VS_OUTPUT
{
    float4 position : POSITION;
    float4 uv : TEXCOORD0;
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
    OUT.position = transform(IN.position.xyz);
    OUT.uv = float4(IN.uv.xyz, 1.0f);
    return OUT;
}

// video colours (Y, U, V with 16..235 range) to RGB
float3 yuv_to_rgb(float3 yuv)
{
    yuv += float3(-0.062745f, -0.50196f, -0.50196f);
    float3 rgb;
    rgb.x = dot(yuv, float3(1.1641444f, -0.0017889f, 1.5957862f));
    rgb.y = dot(yuv, float3(1.1641444f, -0.3914428f, -0.8134821f));
    rgb.z = dot(yuv, float3(1.1641444f, 2.0178256f, -0.0012458f));
    return rgb;
}

// left half = colour, right half = alpha
float4 ps_main(VS_OUTPUT IN) : COLOR
{
    float4 result;
    float2 uv = float2(0.5f, 1.0f) * IN.uv.xy;
    result.xyz = yuv_to_rgb(float3(tex2D(sampler0, uv).x, tex2D(sampler1, uv).x, tex2D(sampler2, uv).x));
    uv = IN.uv.xy * float2(0.5f, 1.0f) + float2(0.5f, 0.0f);
    result.w = yuv_to_rgb(float3(tex2D(sampler0, uv).x, tex2D(sampler1, uv).x, tex2D(sampler2, uv).x)).x;
    return result;
}

technique tec0
{
    pass P0
    {
        VertexShader = compile vs_3_0 vs_main();
        PixelShader = compile ps_3_0 ps_main();
    }
}
