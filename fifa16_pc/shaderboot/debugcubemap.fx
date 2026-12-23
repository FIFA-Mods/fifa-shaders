// debugcubemap.fx
// build: tools/fxtool.py build (D3DCompiler_46) - output is byte-identical to the FIFA 16 .fxo

string MatrixOrder = "gl";

float4x4 ViewProjection : ViewProjection;
float3 EyePt : EyePt;
float4 center : debugcubemap;

TextureCube tex_cubemap;

SamplerState sampler0 = sampler_state
{
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = Linear;
    AddressU = Clamp;
    AddressV = Clamp;
};

struct VS_INPUT
{
    float3 position : POSITION0;
    float3 normal : NORMAL0;
};

struct VS_OUTPUT
{
    float4 position : SV_POSITION;
    float3 direction : TEXCOORD0;
    float3 view : TEXCOORD1;             // not used by the pixel shader
};

VS_OUTPUT vs_main(VS_INPUT IN)
{
    VS_OUTPUT OUT;
    float3 worldPos = IN.position + center.xyz;
    OUT.position = mul(float4(worldPos, 1.0f), ViewProjection);
    OUT.direction = normalize(IN.position);
    OUT.view = normalize(EyePt - worldPos);
    return OUT;
}

float4 ps_main(VS_OUTPUT IN) : SV_Target
{
    return sqrt(tex_cubemap.Sample(sampler0, normalize(IN.direction)));
}

technique T0
{
    pass P0
    {
        AlphaBlendEnable = false;
        ZEnable = true;
        ZWriteEnable = true;
        CullMode = None;
        VertexShader = compile vs_4_0 vs_main();
        PixelShader = compile ps_4_0 ps_main();
    }
}
