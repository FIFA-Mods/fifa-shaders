// cs_motionblur.fx
// build: tools/fxtool.py build (D3DCompiler_46) - output is byte-identical to the FIFA 16 .fxo

Texture2D in_velocity_texture;
RWTexture2D<float2> out_velocity_tilemax_texture;

groupshared float2 velocity[16][16];

float2 longer(float2 a, float2 b) { return dot(b, b) > dot(a, a) ? b : a; }

// longest velocity of 16 x 16 pixels
[numthreads(16, 16, 1)]
void cs_main(uint3 groupId : SV_GroupID, uint3 inGroup : SV_GroupThreadID, uint3 id : SV_DispatchThreadID)
{
    uint x = inGroup.x;
    uint y = inGroup.y;
    float2 value = in_velocity_texture.Load(int3(id.xy, 0)).xy;
    velocity[x][y] = value;
    GroupMemoryBarrierWithGroupSync();

    // columns: two threads with eight values each (there is no barrier between the steps)
    if (y > 1)
        return;
    float3 longest = 0.0f;      // x = square of the length, yz = velocity
    [loop] for (int i = 0; i < 8; i++)
    {
        float3 v;
        v.yz = velocity[y * 8 + i][x];
        v.x = dot(v.yz, v.yz);
        if (v.x > longest.x)
            longest = v;
    }
    velocity[y][x] = longest.yz;
    if (y < 1)
    {
        velocity[0][x] = longer(velocity[0][x], velocity[1][x]);

        // the first row
        if (x < 8)
            velocity[0][x] = longer(velocity[0][x], velocity[0][x + 8]);
        if (x < 4)
            velocity[0][x] = longer(velocity[0][x], velocity[0][x + 4]);
        if (x < 2)
            velocity[0][x] = longer(velocity[0][x], velocity[0][x + 2]);
        if (x < 1)
            velocity[0][0] = longer(velocity[0][0], velocity[0][1]);
    }
    if (x == 0 && y == 0)
        out_velocity_tilemax_texture[groupId.xy] = velocity[0][0];
}

technique MB_TILEMAX_CS
{
    pass p0
    {
        ComputeShader = compile cs_5_0 cs_main();
    }
}
