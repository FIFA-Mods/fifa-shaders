// adaptYV12AShader.fx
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
sampler2D ySampler : MATERIAL < string Texture = "texture0"; > = sampler_state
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
sampler2D uSampler : MATERIAL < string Texture = "texture1"; > = sampler_state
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
sampler2D vSampler : MATERIAL < string Texture = "texture2"; > = sampler_state
{
    DEFAULT_SAMPLER_STATES
    Texture = <texture2>;
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = Linear;
    AddressU = Wrap;
    AddressV = Wrap;
};

texture texture3 : MATERIAL;
sampler2D aSampler : MATERIAL < string Texture = "texture3"; > = sampler_state
{
    DEFAULT_SAMPLER_STATES
    Texture = <texture3>;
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

float4 ps_main(VS_OUTPUT IN) : COLOR
{
    float4 result;
    result.xyz = yuv_to_rgb(float3(tex2D(ySampler, IN.uv.xy).x, tex2D(uSampler, IN.uv.xy).x, tex2D(vSampler, IN.uv.xy).x));
    result.w = (tex2D(aSampler, IN.uv.xy).x - 0.062745f) * 1.1641444f;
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
