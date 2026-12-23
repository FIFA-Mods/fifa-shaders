// fieldlines.fx
// build: tools/fxtool.py build (D3DCompiler_46) - output is byte-identical to the FIFA 16 .fxo

string MatrixOrder = "gl";

SamplerState Sampler_LinearWrap = sampler_state
{
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = Linear;
    AddressU = Wrap;
    AddressV = Wrap;
};

SamplerState Sampler_AnisoWrap = sampler_state
{
    MinFilter = Anisotropic;
    MagFilter = Linear;
    MipFilter = Linear;
    AddressU = Wrap;
    AddressV = Wrap;
    MaxAnisotropy = 2;
};

SamplerState Sampler_LinearBorder = sampler_state
{
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = Linear;
    AddressU = Border;
    AddressV = Border;
};

SamplerState Sampler_LinearClamp = sampler_state
{
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = Linear;
    AddressU = Clamp;
    AddressV = Clamp;
};

SamplerState Sampler_PointWrap = sampler_state
{
    MinFilter = Point;
    MagFilter = Point;
    MipFilter = Point;
    AddressU = Wrap;
    AddressV = Wrap;
};

SamplerState Sampler_PointClamp = sampler_state
{
    MinFilter = Point;
    MagFilter = Point;
    MipFilter = None;
    AddressU = Clamp;
    AddressV = Clamp;
};

float4 vparams;
float4 vboxes[5];
float4 vcircles[5];
float4 vclipboxes[3];
float4 pitchSize = { 5250.0f, 3400.0f, 512.0f, 256.0f };

struct VS_INPUT
{
    float4 position : POSITION0;         // xy = position, zw = texture coordinates
};

struct VS_OUTPUT
{
    float2 uv : TEXCOORD0;
    float4 position : SV_POSITION;
};

VS_OUTPUT vs_main(VS_INPUT IN)
{
    VS_OUTPUT OUT;
    OUT.uv = IN.position.zw;
    OUT.position = float4(IN.position.xy, 0.0f, 1.0f);
    return OUT;
}

// vparams: x = width of a line, yz = range of the soft edge

// smooth 0..1, result is 0 at the inner edge of the line
float box_line(float2 pos, float4 box)
{
    float2 inside = box.zw - abs(pos - box.xy);
    float2 edge = vparams.x - inside;
    float2 dist = clamp(edge, 0.0f, vparams.x);
    float amount = smoothstep(0.0f, 0.4f, max(dist.x, dist.y) / vparams.x);
    return min(min(sign(min(inside.x, inside.y)), sign(max(edge.x, edge.y))), amount);
}

// line of a circle, only inside of a box
float arc_line(float2 pos, float4 circle, float4 box)
{
    float2 inside = box.zw - abs(pos - box.xy);
    float2 ring;
    ring.x = circle.z - length(pos - circle.xy);
    ring.y = vparams.x - ring.x;
    inside = min(inside, ring);
    float amount = clamp(ring.y, 0.0f, vparams.x) / vparams.x;
    amount = 1.0f - abs((amount - 0.5f) * 2.0f);
    return amount * sign(min(inside.x, inside.y));
}

// filled circle
float spot(float2 pos, float4 circle)
{
    float inside = circle.z - length(pos - circle.xy);
    return smoothstep(0.0f, 0.8f, clamp(inside, 0.0f, circle.z)) * sign(inside);
}

// the lines of one half of the pitch
float4 ps_main(VS_OUTPUT IN) : SV_Target
{
    float2 pos = IN.uv * pitchSize.xy;
    float lines = box_line(pos, vboxes[3]);
    lines = max(lines, box_line(pos, vboxes[4]));
    lines = max(box_line(pos, vboxes[2]), lines);
    lines = max(box_line(pos, vboxes[1]), lines);
    lines = max(box_line(pos, vboxes[0]), lines);
    lines = max(arc_line(pos, vcircles[2], vclipboxes[2]), lines);
    lines = max(arc_line(pos, vcircles[1], vclipboxes[1]), lines);
    lines = max(arc_line(pos, vcircles[0], vclipboxes[0]), lines);
    lines = max(spot(pos, vcircles[4]), lines);
    lines = max(spot(pos, vcircles[3]), lines);
    clip(lines - 0.00001f);
    return smoothstep(vparams.y, vparams.z, lines);
}

technique fieldlines_texture
{
    pass p0
    {
        AlphaBlendEnable = false;
        ZEnable = false;
        ZWriteEnable = false;
        CullMode = None;
        VertexShader = compile vs_5_0 vs_main();
        PixelShader = compile ps_5_0 ps_main();
    }
}
