// flatshadowblur.fx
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

Texture2D resample_texture;

SamplerState resample_sampler = sampler_state
{
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = None;
    AddressU = Clamp;
    AddressV = Clamp;
};

Texture2D passthrough_texture;

SamplerState passthrough_sampler = sampler_state
{
    MinFilter = Point;
    MagFilter = Point;
    MipFilter = None;
    AddressU = Clamp;
    AddressV = Clamp;
};

float4 fs_sample_offset0 : global = { 0.0f, 0.000244141f, 0.00048828f, 0.000732422f };
float4 fs_sample_weight0 : global = { 0.11957152f, 0.11310982f, 0.1069973f, 0.0f };
float4 fs_sample_offset0_lod1 : global = { 0.0f, 0.000244141f, 0.00048828f, 0.000732422f };
float4 fs_sample_weight0_lod1 : global = { 0.34579113f, 0.3271044f, 0.0f, 0.0f };
float4 eye_position : global = { 0.0f, 0.0f, 0.0f, 0.0f };
float4 card_extents : global = { 0.0f, 0.0f, 0.0f, 0.0f };
float2 penumbra_kernel_scale_blend_min_max_dist : global;
float2 penumbra_kernel_scale_offset : global = { 9.0f, 0.0f };

struct VS_INPUT
{
    float4 position : POSITION0;         // xy = position, zw = texture coordinates
};

struct VS_OUTPUT
{
    float2 uv : TEXCOORD0;
    float4 position : SV_POSITION;
};

struct VS_OUTPUT_3X3
{
    float4 uv01 : TEXCOORD0;
    float4 uv23 : TEXCOORD1;
    float4 uv45 : TEXCOORD2;
    float4 uv67 : TEXCOORD3;
    float2 uv8 : TEXCOORD4;
    float4 position : SV_POSITION;
};

struct VS_OUTPUT_LINE
{
    float4 uv01 : TEXCOORD0;
    float2 uv2 : TEXCOORD1;
    float4 position : SV_POSITION;
};

VS_OUTPUT vs_main(VS_INPUT IN)
{
    VS_OUTPUT OUT;
    OUT.uv = IN.position.zw;
    OUT.position = float4(IN.position.xy, 0.0f, 1.0f);
    return OUT;
}

float ps_passthrough(VS_OUTPUT IN) : SV_Target
{
    return passthrough_texture.Sample(passthrough_sampler, IN.uv).x;
}

float ps_applyintensity(VS_OUTPUT IN) : SV_Target
{
    return passthrough_texture.Sample(passthrough_sampler, IN.uv).x;
}

// The cards are 512 pixels wide, 8 x 8 of them are in the texture. card = upper left corner of the card in the texture.
float2 card_corner(float2 pixel)
{
    return ((uint2)pixel / 512) / 8.0f;
}

// samples only inside of the card
float sample_card(float2 uv, float2 card)
{
    return resample_texture.Sample(resample_sampler, clamp(uv, card, card + 511.0f / 4096.0f)).x;
}

// 3 x 3 pixels, line by line
VS_OUTPUT_3X3 vs_3x3(VS_INPUT IN)
{
    VS_OUTPUT_3X3 OUT;
    float2 uv = IN.position.zw;
    float2 d = fs_sample_offset0.xy;
    OUT.uv01 = float4(uv.x - d.y, uv.y - d.y, uv.x - d.x, uv.y - d.y);
    OUT.uv23 = float4(uv.x + d.y, uv.y - d.y, uv.x - d.y, uv.y);
    OUT.uv45 = float4(uv.x - d.x, uv.y, uv.x + d.y, uv.y);
    OUT.uv67 = float4(uv.x - d.y, uv.y + d.y, uv.x - d.x, uv.y + d.y);
    OUT.uv8 = float2(uv.x + d.y, uv.y + d.y);
    OUT.position = float4(IN.position.xy, 0.0f, 1.0f);
    return OUT;
}

// blurs the shape of the shadow: every sample is 0 or 1
float ps_3x3(VS_OUTPUT_3X3 IN) : SV_Target
{
    float2 card = card_corner(IN.position.xy);
    float4 a, b;
    a.x = sample_card(IN.uv01.xy, card);
    a.y = sample_card(IN.uv01.zw, card);
    a.z = sample_card(IN.uv23.xy, card);
    a.w = sample_card(IN.uv23.zw, card);
    b.x = sample_card(IN.uv45.xy, card);
    b.y = sample_card(IN.uv45.zw, card);
    b.z = sample_card(IN.uv67.xy, card);
    b.w = sample_card(IN.uv67.zw, card);
    float c = sample_card(IN.uv8, card);

    float result = dot(step(1.0f / 256.0f, a), fs_sample_weight0.zyzy);
    result += dot(step(1.0f / 256.0f, b), fs_sample_weight0.xyzy);
    result += step(1.0f / 256.0f, c) * fs_sample_weight0.z;
    return result;
}

// Near the camera the width of the filter depends on the shadow: a strong one (near the ground) stays sharp, a weak one gets soft.
// Far away the width is always one pixel.
float ps_penumbra(VS_OUTPUT IN) : SV_Target
{
    // place on the pitch, card_extents: xy = corner, zw = size of the card
    float2 local = IN.position.xy % 512.0f;
    float3 worldPos;
    worldPos.xz = local * card_extents.zw * (1.0f / 512.0f) + card_extents.xy;
    worldPos.y = 0.0f;

    float2 range = penumbra_kernel_scale_blend_min_max_dist;
    float dist = clamp(length(worldPos - eye_position.xyz), range.x, range.y);
    float far = (dist - range.x) / (range.y - range.x);

    float shadow = resample_texture.Sample(resample_sampler, IN.uv).x;
    float scale = lerp(penumbra_kernel_scale_offset.y, 1.0f, far) + (1.0f - shadow) * penumbra_kernel_scale_offset.x;
    scale = shadow > 0.0f ? scale : 1.0f;
    scale = lerp(scale, 1.0f, far);

    // the 3 x 3 samples without the centre, two per variable
    float d = scale * (1.0f / 4096.0f);
    float4 uv01 = float4(IN.uv.x - d, IN.uv.y - d, IN.uv.x, IN.uv.y - d);
    float4 uv23 = float4(IN.uv.x + d, IN.uv.y - d, IN.uv.x - d, IN.uv.y);
    float4 uv45 = float4(IN.uv.x + d, IN.uv.y, IN.uv.x - d, IN.uv.y + d);
    float4 uv67 = float4(IN.uv.x, IN.uv.y + d, IN.uv.x + d, IN.uv.y + d);
    float4 card = card_corner(IN.position.xy).xyxy;
    uv01 = clamp(uv01, card, card + 511.0f / 4096.0f);
    uv23 = clamp(uv23, card, card + 511.0f / 4096.0f);
    uv45 = clamp(uv45, card, card + 511.0f / 4096.0f);
    uv67 = clamp(uv67, card, card + 511.0f / 4096.0f);

    float4 a, b;
    a.x = resample_texture.Sample(resample_sampler, uv01.xy).x;
    a.y = resample_texture.Sample(resample_sampler, uv01.zw).x;
    a.z = resample_texture.Sample(resample_sampler, uv23.xy).x;
    a.w = resample_texture.Sample(resample_sampler, uv23.zw).x;
    b.x = resample_texture.Sample(resample_sampler, uv45.xy).x;
    b.y = resample_texture.Sample(resample_sampler, uv45.zw).x;
    b.z = resample_texture.Sample(resample_sampler, uv67.xy).x;
    b.w = resample_texture.Sample(resample_sampler, uv67.zw).x;
    return dot(a, fs_sample_weight0.zyzy) + dot(b, fs_sample_weight0.yzyz) + shadow * fs_sample_weight0.x;
}

VS_OUTPUT_LINE vs_horizontal(VS_INPUT IN)
{
    VS_OUTPUT_LINE OUT;
    float2 uv = IN.position.zw;
    OUT.uv01 = float4(uv + float2(-1.0f / 4096.0f, 0.0f), uv);
    OUT.uv2 = uv + float2(1.0f / 4096.0f, 0.0f);
    OUT.position = float4(IN.position.xy, 0.0f, 1.0f);
    return OUT;
}

// three pixels, the card ends at pixel 0 and 511
float ps_horizontal(VS_OUTPUT_LINE IN) : SV_Target
{
    float3 a;
    a.x = resample_texture.Sample(resample_sampler, IN.uv01.xy).x;
    a.y = resample_texture.Sample(resample_sampler, IN.uv01.zw).x;
    a.z = resample_texture.Sample(resample_sampler, IN.uv2).x;
    uint pixel = (uint)IN.position.x % 512;
    a.x = pixel > 0 ? a.x : a.y;
    a.z = pixel < 511 ? a.z : a.y;
    return dot(a, float3(0.32710442f, 0.34579113f, 0.32710442f));
}

VS_OUTPUT_LINE vs_vertical(VS_INPUT IN)
{
    VS_OUTPUT_LINE OUT;
    float2 uv = IN.position.zw;
    OUT.uv01 = float4(uv + float2(0.0f, -1.0f / 4096.0f), uv);
    OUT.uv2 = uv + float2(0.0f, 1.0f / 4096.0f);
    OUT.position = float4(IN.position.xy, 0.0f, 1.0f);
    return OUT;
}

// three pixels, the card ends at pixel 0 and 511
float ps_vertical(VS_OUTPUT_LINE IN) : SV_Target
{
    float3 a;
    a.x = resample_texture.Sample(resample_sampler, IN.uv01.xy).x;
    a.y = resample_texture.Sample(resample_sampler, IN.uv01.zw).x;
    a.z = resample_texture.Sample(resample_sampler, IN.uv2).x;
    uint pixel = (uint)IN.position.y % 512;
    a.x = pixel > 0 ? a.x : a.y;
    a.z = pixel < 511 ? a.z : a.y;
    return dot(a, float3(0.32710442f, 0.34579113f, 0.32710442f));
}

// average of five or three pixels, for the indirect shadow with cards of 128 pixels
float ps_box5_horizontal(VS_OUTPUT IN) : SV_Target
{
    uint pixel = (uint)IN.position.x % 128;
    int3 p = int3(IN.position.xy, 0);
    float center = resample_texture.Load(p, int2(0, 0)).x;
    float3 a;
    a.x = pixel > 1 ? resample_texture.Load(p, int2(-2, 0)).x : center;
    a.y = pixel > 0 ? resample_texture.Load(p, int2(-1, 0)).x : center;
    a.z = center;
    float2 b;
    b.x = pixel < 127 ? resample_texture.Load(p, int2(1, 0)).x : center;
    b.y = pixel < 126 ? resample_texture.Load(p, int2(2, 0)).x : center;
    return dot(a, 1.0f / 5.0f) + dot(b, 1.0f / 5.0f);
}

float ps_box5_vertical(VS_OUTPUT IN) : SV_Target
{
    uint pixel = (uint)IN.position.y % 128;
    int3 p = int3(IN.position.xy, 0);
    float center = resample_texture.Load(p, int2(0, 0)).x;
    float3 a;
    a.x = pixel > 1 ? resample_texture.Load(p, int2(0, -2)).x : center;
    a.y = pixel > 0 ? resample_texture.Load(p, int2(0, -1)).x : center;
    a.z = center;
    float2 b;
    b.x = pixel < 127 ? resample_texture.Load(p, int2(0, 1)).x : center;
    b.y = pixel < 126 ? resample_texture.Load(p, int2(0, 2)).x : center;
    return dot(a, 1.0f / 5.0f) + dot(b, 1.0f / 5.0f);
}

float ps_box3_horizontal(VS_OUTPUT IN) : SV_Target
{
    uint pixel = (uint)IN.position.x % 128;
    int3 p = int3(IN.position.xy, 0);
    float center = resample_texture.Load(p, int2(0, 0)).x;
    float3 a;
    a.x = pixel > 0 ? resample_texture.Load(p, int2(-1, 0)).x : center;
    a.y = center;
    a.z = pixel < 127 ? resample_texture.Load(p, int2(1, 0)).x : center;
    return dot(a, 1.0f / 3.0f);
}

float ps_box3_vertical(VS_OUTPUT IN) : SV_Target
{
    uint pixel = (uint)IN.position.y % 128;
    int3 p = int3(IN.position.xy, 0);
    float center = resample_texture.Load(p, int2(0, 0)).x;
    float3 a;
    a.x = pixel > 0 ? resample_texture.Load(p, int2(0, -1)).x : center;
    a.y = center;
    a.z = pixel < 127 ? resample_texture.Load(p, int2(0, 1)).x : center;
    return dot(a, 1.0f / 3.0f);
}

float ps_clear(VS_OUTPUT IN) : SV_Target
{
    return 0.0f;
}

technique blur_passthrough
{
    pass p0
    {
        AlphaBlendEnable = false;
        DestBlend = One;
        BlendOp = Max;
        ZEnable = false;
        ZWriteEnable = false;
        VertexShader = compile vs_5_0 vs_main();
        PixelShader = compile ps_5_0 ps_passthrough();
    }
}

technique blur_applyintensity
{
    pass p0
    {
        AlphaBlendEnable = false;
        DestBlend = One;
        BlendOp = Max;
        ZEnable = false;
        ZWriteEnable = false;
        VertexShader = compile vs_5_0 vs_main();
        PixelShader = compile ps_5_0 ps_applyintensity();
    }
}

technique blur_3x3
{
    pass p0
    {
        AlphaBlendEnable = false;
        DestBlend = One;
        BlendOp = Max;
        ZEnable = false;
        ZWriteEnable = false;
        VertexShader = compile vs_5_0 vs_3x3();
        PixelShader = compile ps_5_0 ps_3x3();
    }
}

technique blur_penumbra
{
    pass p0
    {
        AlphaBlendEnable = false;
        DestBlend = One;
        BlendOp = Max;
        ZEnable = false;
        ZWriteEnable = false;
        VertexShader = compile vs_5_0 vs_main();
        PixelShader = compile ps_5_0 ps_penumbra();
    }
}

technique RESAMPLE_H3_R_TILES
{
    pass p0
    {
        AlphaBlendEnable = false;
        ZEnable = false;
        ZWriteEnable = false;
        VertexShader = compile vs_5_0 vs_horizontal();
        PixelShader = compile ps_5_0 ps_horizontal();
    }
}

technique RESAMPLE_V3_R_TILES
{
    pass p0
    {
        AlphaBlendEnable = false;
        ZEnable = false;
        ZWriteEnable = false;
        VertexShader = compile vs_5_0 vs_vertical();
        PixelShader = compile ps_5_0 ps_vertical();
    }
}

technique RESAMPLE_INDIRECT_H5_R_TILES
{
    pass p0
    {
        AlphaBlendEnable = false;
        ZEnable = false;
        ZWriteEnable = false;
        VertexShader = compile vs_5_0 vs_main();
        PixelShader = compile ps_5_0 ps_box5_horizontal();
    }
}

technique RESAMPLE_INDIRECT_V5_R_TILES
{
    pass p0
    {
        AlphaBlendEnable = false;
        ZEnable = false;
        ZWriteEnable = false;
        VertexShader = compile vs_5_0 vs_main();
        PixelShader = compile ps_5_0 ps_box5_vertical();
    }
}

technique RESAMPLE_INDIRECT_H3_R_TILES
{
    pass p0
    {
        AlphaBlendEnable = false;
        ZEnable = false;
        ZWriteEnable = false;
        VertexShader = compile vs_5_0 vs_main();
        PixelShader = compile ps_5_0 ps_box3_horizontal();
    }
}

technique RESAMPLE_INDIRECT_V3_R_TILES
{
    pass p0
    {
        AlphaBlendEnable = false;
        ZEnable = false;
        ZWriteEnable = false;
        VertexShader = compile vs_5_0 vs_main();
        PixelShader = compile ps_5_0 ps_box3_vertical();
    }
}

technique clear
{
    pass p0
    {
        AlphaBlendEnable = false;
        ZEnable = false;
        ZWriteEnable = false;
        VertexShader = compile vs_5_0 vs_main();
        PixelShader = compile ps_5_0 ps_clear();
    }
}
