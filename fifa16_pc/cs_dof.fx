// cs_dof.fx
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

cbuffer DofParams
{
    float4 screenInfo;
    float4 dof_coeff_phy;
    float4 dof_coeff;
    float4 dof_coc;
    float dof_mode;
};

Texture2D in_depth_texture;
Texture2D frame_buffer_coc;
RWTexture2D<uint> out_coc_tile_minmax_texture;

groupshared float2 minmax[8][8];

float2 join(float2 a, float2 b) { return float2(min(a.x, b.x), max(a.y, b.y)); }

// smallest and largest blur of 8 x 8 pixels, 4 bits each
[numthreads(8, 8, 1)]
void cs_main(uint3 groupId : SV_GroupID, uint3 inGroup : SV_GroupThreadID, uint3 id : SV_DispatchThreadID)
{
    uint x = inGroup.x;
    uint y = inGroup.y;
    float coc = frame_buffer_coc.Load(int3(id.xy, 0)).x;
    minmax[y][x] = coc;
    GroupMemoryBarrierWithGroupSync();

    // columns: 8 rows to 4, 2 and 1 (there is no barrier between the steps)
    if (y > 4)
        return;
    minmax[y][x] = join(minmax[y][x], minmax[y + 4][x]);
    if (y > 2)
        return;
    minmax[y][x] = join(minmax[y][x], minmax[y + 2][x]);
    if (y < 1)
    {
        minmax[0][x] = join(minmax[0][x], minmax[1][x]);

        // the first row
        if (x < 4)
            minmax[0][x] = join(minmax[0][x], minmax[0][x + 4]);
        if (x < 2)
            minmax[0][x] = join(minmax[0][x], minmax[0][x + 2]);
        if (x < 1)
            minmax[0][0] = join(minmax[0][0], minmax[0][1]);
    }
    if (x == 0 && y == 0)
    {
        int2 value = min((int2)(minmax[0][0] * 10.0f), 15);
        out_coc_tile_minmax_texture[groupId.xy] = ((value.x & 15) << 4) | (value.y & 15);
    }
}

technique DOF_TILEMINMAX_CS
{
    pass p0
    {
        ComputeShader = compile cs_5_0 cs_main();
    }
}
