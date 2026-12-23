// final.fx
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

float4 screen_info : pfx_common;
float4 camera_info : pfx_common;
int msaa_numSamples : pfx_common;

Texture2D depthmap_texture;

SamplerState depthmap_sampler = sampler_state
{
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = None;
    AddressU = Clamp;
    AddressV = Clamp;
};

Texture2D depthmap_point_texture;

SamplerState depthmap_pointsampler = sampler_state
{
    MinFilter = Point;
    MagFilter = Point;
    MipFilter = None;
    AddressU = Clamp;
    AddressV = Clamp;
};

Texture2D frame_buffer_texture;

SamplerState frame_buffer_sampler = sampler_state
{
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = None;
    AddressU = Clamp;
    AddressV = Clamp;
};

Texture2D frame_buffer_pointtexture;

SamplerState frame_buffer_pointsampler = sampler_state
{
    MinFilter = Point;
    MagFilter = Point;
    MipFilter = None;
    AddressU = Clamp;
    AddressV = Clamp;
};

float4 PixelOutputConstants = { 1.0f, 1.0f, 1.0f, 1.0f };

Texture2D crossfade_map_pointtexture;

SamplerState crossfade_map_pointsampler = sampler_state
{
    MinFilter = Point;
    MagFilter = Point;
    MipFilter = None;
    AddressU = Clamp;
    AddressV = Clamp;
};

float4 blit_params : pfx_final = { 0.0f, 1.0f, 1.0f, 0.0f };
int ssaa : pfx_final = 1;

struct VS_INPUT
{
    float4 position : POSITION0;         // xy = position, zw = uv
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

struct PS_OUTPUT_CLEAR
{
    float4 color : SV_Target;
    float depth : SV_Depth;
};

// blit_params: x = brightness (added), y = contrast (factor), z = fade
float4 ps_blit(VS_OUTPUT IN) : SV_Target
{
    float3 color = frame_buffer_pointtexture.Sample(frame_buffer_pointsampler, IN.uv).xyz;
    return float4(blit_params.y * color + blit_params.x, 1.0f);
}

float4 ps_fade(VS_OUTPUT IN) : SV_Target
{
    float3 color = frame_buffer_pointtexture.Sample(frame_buffer_pointsampler, IN.uv).xyz;
    float2 bc = blit_params.xy * blit_params.z;
    return float4(bc.y * color + bc.x, 1.0f);
}

float4 ps_crossfade(VS_OUTPUT IN) : SV_Target
{
    float3 color = frame_buffer_pointtexture.Sample(frame_buffer_pointsampler, IN.uv).xyz;
    color = lerp(crossfade_map_pointtexture.Sample(crossfade_map_pointsampler, IN.uv).xyz, color, blit_params.z);
    return float4(blit_params.y * color + blit_params.x, 1.0f);
}

// average of ssaa x ssaa pixels
float3 downsample(float2 position)
{
    int2 pixel = (int2)position;
    float3 color = 0.0f;
    int count = 0;
    for (int y = pixel.y * ssaa; y < (pixel.y + 1) * ssaa; y++)
        for (int x = pixel.x * ssaa; x < (pixel.x + 1) * ssaa; x++)
        {
            color += frame_buffer_pointtexture.Load(int3(x, y, 0)).xyz;
            count++;
        }
    return color / count;
}

float4 ps_blit_ssaa(VS_OUTPUT IN) : SV_Target
{
    float3 color = downsample(IN.position.xy);
    return float4(blit_params.y * color + blit_params.x, 1.0f);
}

float4 ps_fade_ssaa(VS_OUTPUT IN) : SV_Target
{
    float3 color = downsample(IN.position.xy);
    float2 bc = blit_params.xy * blit_params.z;
    return float4(bc.y * color + bc.x, 1.0f);
}

float4 ps_crossfade_ssaa(VS_OUTPUT IN) : SV_Target
{
    float3 color = downsample(IN.position.xy);
    color = lerp(crossfade_map_pointtexture.Sample(crossfade_map_pointsampler, IN.uv).xyz, color, blit_params.z);
    return float4(blit_params.y * color + blit_params.x, 1.0f);
}

float4 vs_clear(VS_INPUT IN) : SV_Position
{
    return float4(IN.position.xy, 1.0f, 1.0f);
}

PS_OUTPUT_CLEAR ps_clear(VS_OUTPUT IN)
{
    PS_OUTPUT_CLEAR OUT;
    OUT.color = 0.0f;
    OUT.depth = 1.0f;
    return OUT;
}

technique BLIT_WITH_BC
{
    pass P0
    {
        AlphaBlendEnable = false;
        ZEnable = false;
        ZWriteEnable = false;
        CullMode = None;
        VertexShader = compile vs_5_0 vs_main();
        PixelShader = compile ps_5_0 ps_blit();
    }
}

technique FADE_WITH_BC
{
    pass P0
    {
        AlphaBlendEnable = false;
        ZEnable = false;
        ZWriteEnable = false;
        CullMode = None;
        VertexShader = compile vs_5_0 vs_main();
        PixelShader = compile ps_5_0 ps_fade();
    }
}

technique CROSSFADE_WITH_BC
{
    pass P0
    {
        AlphaBlendEnable = false;
        ZEnable = false;
        ZWriteEnable = false;
        CullMode = None;
        VertexShader = compile vs_5_0 vs_main();
        PixelShader = compile ps_5_0 ps_crossfade();
    }
}

technique BLIT_WITH_BC_SSAA
{
    pass P0
    {
        AlphaBlendEnable = false;
        ZEnable = false;
        ZWriteEnable = false;
        CullMode = None;
        VertexShader = compile vs_5_0 vs_main();
        PixelShader = compile ps_5_0 ps_blit_ssaa();
    }
}

technique FADE_WITH_BC_SSAA
{
    pass P0
    {
        AlphaBlendEnable = false;
        ZEnable = false;
        ZWriteEnable = false;
        CullMode = None;
        VertexShader = compile vs_5_0 vs_main();
        PixelShader = compile ps_5_0 ps_fade_ssaa();
    }
}

technique CROSSFADE_WITH_BC_SSAA
{
    pass P0
    {
        AlphaBlendEnable = false;
        ZEnable = false;
        ZWriteEnable = false;
        CullMode = None;
        VertexShader = compile vs_5_0 vs_main();
        PixelShader = compile ps_5_0 ps_crossfade_ssaa();
    }
}

technique CLEAR_SCREEN
{
    pass P0
    {
        AlphaBlendEnable = false;
        ZEnable = true;
        ZWriteEnable = true;
        ZFunc = Always;
        CullMode = None;
        VertexShader = compile vs_5_0 vs_clear();
        PixelShader = compile ps_5_0 ps_clear();
    }
}
