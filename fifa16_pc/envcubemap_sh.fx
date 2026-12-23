// envcubemap_sh.fx
// build: tools/fxtool.py build (D3DCompiler_46) - output is byte-identical to the FIFA 16 .fxo

Texture2DArray in_env_texture : register(t0);

// for every side of the cube: direction of x and y of the picture, direction of the side
float4 face2DMapping[6][3] = {
    { { 0.0f, 0.0f, -1.0f, 0.0f }, { 0.0f, -1.0f, 0.0f, 0.0f }, { 1.0f, 0.0f, 0.0f, 0.0f } },
    { { 0.0f, 0.0f, 1.0f, 0.0f }, { 0.0f, -1.0f, 0.0f, 0.0f }, { -1.0f, 0.0f, 0.0f, 0.0f } },
    { { 1.0f, 0.0f, 0.0f, 0.0f }, { 0.0f, 0.0f, 1.0f, 0.0f }, { 0.0f, 1.0f, 0.0f, 0.0f } },
    { { 1.0f, 0.0f, 0.0f, 0.0f }, { 0.0f, 0.0f, -1.0f, 0.0f }, { 0.0f, -1.0f, 0.0f, 0.0f } },
    { { 1.0f, 0.0f, 0.0f, 0.0f }, { 0.0f, -1.0f, 0.0f, 0.0f }, { 0.0f, 0.0f, 1.0f, 0.0f } },
    { { -1.0f, 0.0f, 0.0f, 0.0f }, { 0.0f, -1.0f, 0.0f, 0.0f }, { 0.0f, 0.0f, -1.0f, 0.0f } }
};
int cubeMapSide;

// one row of the cube map: xyz = colour of the 9 coefficients, w of the first one = sum of the solid angles
struct SH_ROW
{
    float4 coefficients[9];
};
RWStructuredBuffer<SH_ROW> out_sh_temp_data : register(u0);

// 9 coefficients per colour, as the lighting effects read them (in_sh_data)
struct SH_DATA
{
    float r[9];
    float g[9];
    float b[9];
    float solidAngle;
};
RWStructuredBuffer<SH_DATA> out_sh_struct_data : register(u1);
Buffer<float4> out_sh_temp_data2;    // not used, real type unknown

int halfNumRows;

StructuredBuffer<SH_ROW> in_sh_temp_data : register(t1);
Buffer<float4> in_sh_temp_data2;    // not used, real type unknown

static const float PI = 3.14159265f;

// direction of a position (-1..1) on a side of the cube
float3 cube_direction(float x, float y)
{
    return normalize(face2DMapping[cubeMapSide][0].xyz * x + y * face2DMapping[cubeMapSide][1].xyz + face2DMapping[cubeMapSide][2].xyz);
}

// The products of the edges are multiplied per component, a cross product would give the area.
float triangle_size(float3 a, float3 b)
{
    return length(a * b) * 0.5f;
}

void sh_basis(float3 n, out float basis[9])
{
    float3 n2 = n * n;
    basis[0] = 0.5f * sqrt(1.0f / PI);
    basis[1] = -sqrt(3.0f / PI) * 0.5f * n.y;
    basis[2] = sqrt(3.0f / PI) * 0.5f * n.z;
    basis[3] = -sqrt(3.0f / PI) * 0.5f * n.x;
    basis[4] = sqrt(15.0f / PI) * n.x * n.y * 0.5f;
    basis[5] = -sqrt(15.0f / PI) * 0.5f * n.y * n.z;
    basis[6] = sqrt(5.0f / PI) * 0.25f * (3.0f * n2.z - 1.0f);
    basis[7] = sqrt(15.0f / PI) * n.x * n.z * -0.5f;
    basis[8] = sqrt(15.0f / PI) * 0.25f * (n2.x - n2.y);
}

// one side of the cube map: every thread adds a part of a row
[numthreads(32, 1, 1)]
void cs_prefilter(uint3 inGroup : SV_GroupThreadID, uint3 id : SV_DispatchThreadID)
{
    float3 sh[9];
    int i;
    [unroll] for (i = 0; i < 9; i++)
        sh[i] = 0.0f;
    uint width, height, slices;
    in_env_texture.GetDimensions(width, height, slices);
    int count = width / 32;
    int size = width;
    float solidAngle = 0.0f;
    for (int k = 0; k < count; k++)
    {
        uint2 pixel = uint2(inGroup.x * count + k, id.y);
        float x = pixel.x;
        float y = pixel.y;
        float3 n = cube_direction((x + 0.5f) * 2.0f / size - 1.0f, (y + 0.5f) * 2.0f / size - 1.0f);

        // the four corners of the pixel
        float x0 = x * 2.0f / size - 1.0f;
        float y0 = y * 2.0f / size - 1.0f;
        float x1 = (x + 1.0f) * 2.0f / size - 1.0f;
        float y1 = (y + 1.0f) * 2.0f / size - 1.0f;
        float3 a = cube_direction(x0, y0);
        float3 b = cube_direction(x0, y1);
        float3 c = cube_direction(x1, y0);
        float3 d = cube_direction(x1, y1);
        float weight = triangle_size(b - a, c - a) + triangle_size(c - b, d - b);

        float3 color = in_env_texture.Load(int4(pixel, cubeMapSide, 0)).xyz;
        float basis[9];
        sh_basis(n, basis);
        [unroll] for (i = 0; i < 9; i++)
            [unroll] for (int channel = 0; channel < 3; channel++)
                sh[i][channel] += color[channel] * basis[i] * weight;
        solidAngle += weight;
    }

    uint row = id.y * 32 + inGroup.x;
    [unroll] for (i = 0; i < 9; i++)
        out_sh_temp_data[row].coefficients[i].xyz += sh[i];
    out_sh_temp_data[row].coefficients[0].w += solidAngle;
}

// adds the second half of the rows to the first one
[numthreads(32, 1, 9)]
void cs_sum(uint3 inGroup : SV_GroupThreadID, uint3 id : SV_DispatchThreadID)
{
    uint from = (id.y + halfNumRows) * 32 + inGroup.x;
    uint to = id.y * 32 + inGroup.x;
    out_sh_temp_data[to].coefficients[inGroup.z] += out_sh_temp_data[from].coefficients[inGroup.z];
}

[numthreads(1, 1, 1)]
void cs_normalize()
{
    float4 sum[9];
    int i;
    [unroll] for (i = 0; i < 9; i++)
        sum[i] = 0.0f;
    for (int k = 0; k < 32; k++)
        [unroll] for (i = 0; i < 9; i++)
            sum[i] += in_sh_temp_data[k].coefficients[i];

    // average for a complete sphere (4 * PI)
    float solidAngle = sum[0].w;
    [unroll] for (i = 0; i < 9; i++)
    {
        float3 color = sum[i].xyz * (4.0f * PI) / solidAngle;
        out_sh_struct_data[0].r[i] = color.x;
        out_sh_struct_data[0].g[i] = color.y;
        out_sh_struct_data[0].b[i] = color.z;
    }
    out_sh_struct_data[0].solidAngle = solidAngle;
}

technique IrradiancePreFilterTempData
{
    pass p0
    {
        ComputeShader = compile cs_5_0 cs_prefilter();
    }
}

technique IrradianceTempDataSum
{
    pass p0
    {
        ComputeShader = compile cs_5_0 cs_sum();
    }
}

technique IrradianceTempDataNormalize
{
    pass p0
    {
        ComputeShader = compile cs_5_0 cs_normalize();
    }
}
