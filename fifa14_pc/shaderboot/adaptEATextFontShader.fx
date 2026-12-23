// adaptEATextFontShader.fx
// build: fxc /T fx_2_0 /Op /Gec (9.29.952.3111) - output is byte-identical to the FIFA 14 .fxo

#define DEFAULT_SAMPLER_STATES BorderColor = 0; MipMapLodBias = 0; MaxMipLevel = 0; MaxAnisotropy = 1;

string MatrixOrder = "gl";
string Convention = "tiburon";
string MaterialSemantic = "yes";
float4x4 World : xform_world;
float4x4 View : xform_camera;
float4x4 Projection : xform_camera;
float nv3dApparentDepth : global = 1e+03f;

texture txGlyphCache : glyphcache;
sampler2D glyphSampler : glyphcache : register(s0) < string Texture = "txGlyphCache"; > = sampler_state
{
    DEFAULT_SAMPLER_STATES
    Texture = <txGlyphCache>;
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = Linear;
    AddressU = Clamp;
    AddressV = Clamp;
};

float4 gGlyphColor : glyphcache;
const float4x4 gRenderXform : glyphcache;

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

// moves the vertex to the depth nv3dApparentDepth (stereo 3D), 0 = off
void apparent_depth(inout float4 pos)
{
    float scale = nv3dApparentDepth / pos.w;
    if (pos.w != 0.0f && nv3dApparentDepth != 0.0f)
        pos = float4(pos.xyz * scale, nv3dApparentDepth);
}

VS_OUTPUT vs_main(VS_INPUT IN)
{
    VS_OUTPUT OUT;
    float4 pos = transform(mul(gRenderXform, float4(IN.position.xyz, 1.0f)).xyz);
    apparent_depth(pos);
    OUT.position = pos;
    OUT.uv = float4(IN.uv.xyz, 1.0f);
    return OUT;
}

float4 ps_main(VS_OUTPUT IN) : COLOR
{
    // red channel = coverage
    return float4(1.0f, 1.0f, 1.0f, tex2D(glyphSampler, IN.uv.xy).x) * gGlyphColor;
}

technique tec0
{
    pass P0
    {
        VertexShader = compile vs_3_0 vs_main();
        PixelShader = compile ps_3_0 ps_main();
    }
}
