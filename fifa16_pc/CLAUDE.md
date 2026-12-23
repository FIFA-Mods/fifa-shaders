# FIFA 16 PC (DirectX 11)

236 effects with 870 shaders, 641 of them different. The general workflow and rules are in the `CLAUDE.md` of the repository root.

- The `.fxo` is EA's own container ("RSF"). The shaders inside are normal DirectX 11 code (mostly shader model 5.0) without reflection.
  Names, constant buffers, default values, states and techniques are stored in tables around them.
- **We write the same notation as for FIFA 14** (`technique`, `pass`, `compile`, `sampler_state`, DX9 state names).
  `fxc` cannot write the container, so `tools/rsf.py` reads the declarations, lets the compiler build every shader and writes the file.
- Compiler: `d3dcompiler_46.dll` from the FIFA 16 folder, default flags, column-major matrices. **Copy it to `tools/`** (64 bit, file version
  9.30.9200.20789, git ignores it). FIFA 14's version 43 gives other code.
- Do not use version 47 from Windows: it removes an offset of zero from `Load`, `Gather` and multisample reads, and 32 effects have such
  reads (for example `flatshadowblur`, `lynx*`, `skyfireworks_*`, `lumbloom`). For everything else we rebuilt it gave the same code.
  The tool only uses 47 to print assembly, because 46 cannot print numbers with full precision.
- The tool was checked with all originals: a skeleton combined with the original shaders gives the identical file for all 236 effects, and
  the generated inputs, outputs and registers are right for all 870 shaders. If something differs, it is in the code you wrote.

Header of a finished file:
```
// bloom.fx
// build: tools/fxtool.py build (D3DCompiler_46) - output is byte-identical to the FIFA 16 .fxo
```

## Notation

The skeleton writes all of this. You only need it to understand or change a file.

| Element | Rule |
|---|---|
| textures and samplers | separate objects: `diffuseTexture.Sample(Sampler_LinearWrap, IN.uv)` |
| `cbuffer` | keep the names, the order and `register(...)`. A register is only written where the compiler would choose another one |
| constants outside of a `cbuffer` | belong to `$Globals`, their order defines the offsets |
| default value | `= { ... }` exists only if the original stores one, also if it is 0 |
| semantic (`: global`), annotation (`< string MATERIAL = "true"; >`) | part of the file, keep them |
| sampler states not written | `AddressW = Clamp`, `MaxAnisotropy = 16`, `BorderColor` 0, `MipMapLodBias = 0`, no `ComparisonFunc` |
| pass states not written | `SrcBlend = One`, `DestBlend = Zero`, `BlendOp = Add`, `ColorWriteEnable = 15`, `ZFunc = LessEqual`, `FillMode = Solid`, no bias |
| no blend, depth or cull state at all in a pass | the original has no such state object. Adding one state creates it |
| `ComputeShader = compile cs_5_0 cs_main();` | compute pass |
| `compile ps_5_0 ps_blur(true)` | the arguments go to the `uniform` parameters of the function. Use this for variants of one shader |
| number of functions | every different `compile` text is one shader in the file. If the original stores the same code twice, `asm` and the skeleton say so: it needs a second function or other arguments |
| flags | `uint` or `int`, never `bool`: `if (bUseLighting)` works with both |
| alpha test | does not exist in DirectX 11: `clip` or `discard` in the pixel shader |

- `struct NAME_element` for a structured buffer is a placeholder. The original only tells the size, find the fields from the way they are used.
- `// not used, real type unknown`: no shader reads this resource, leave the line as it is.
- `Grass*` and `grasscoveragemap` have declarations behind the first technique. A function that needs them must stand behind them too:
  write a prototype of the entry point before the technique.

## Reading the listing

`asm` shows the inputs and outputs first, then the instructions with real names.

| You see | Meaning |
|---|---|
| `in  v1.xyzw NORMAL0 only .xyz used` | the input is a `float4`, the code reads three components. Unused inputs must stay in the structure |
| `out o1.xyz TEXCOORD0 only .xz used` | `.y` is never written. `(VS_OUTPUT)0` would write it |
| `WorldViewProjection[register 2]` | register 2 of a matrix is its third **column** |
| `CardVPTransforms[register r0.w + 1]` | the index counts registers: a `float4x4` array is indexed with `index * 4` |
| `(texWidth, texHeight, ...)` | the instruction reads several small constants at once, one name per component |
| `diffuseTexture.wxyz` with target `r0.x` | the target component decides: here `r0.x` gets `.w` |
| `l(0.0022162597)`, `l(-0.0)`, `l(5)` | literals are exact, all digits matter. No dot: an integer or 0 |

## Reading the differences

| You see | Usual fix |
|---|---|
| `mul r0, a, b` instead of `mul r0, b, a` | swap the operands in the source; `cross(a, b)` and `-cross(b, a)` differ too |
| `mul` + `add` where ours has `mad` | compute the products in separate statements, one per component, then add |
| the same, but the `mul` is in front of an `if` and the `add` inside of it | set the value inside of a second `if` with the same condition, the compiler removes that `if` later: see "Shadow on the pitch" |
| `-0.0` where the original has `0` | a negative number was multiplied by 0: choose the vector with `?:` instead of multiplying with a direction |
| `add -0.5` + `add x, x` where ours has `mad x, 2.0, -1.0` | `(x - 0.5f) * 2.0f` instead of `x * 2.0f - 1.0f` |
| a value is calculated much earlier than in ours | calculate it in the caller and pass it to the function, or move the statement |
| `loop` where the original has the repeated code | `[unroll] for (...)`. Loops with texture reads stay loops without it |
| `movc` where the original has `if_nz` ... `else` | `[branch] if (...)`; without the attribute small branches are flattened |
| `div r, l(1.0), x` + `mul` instead of one `div` | store `1.0f / x` in a variable |
| other registers or order, same instructions | change the statement order |
| almost every line differs, but only in register numbers | one early `mul` or `mov` is in another place. Fix the first real difference and compare again |
| `mul (roughness, specular, ...), r0` instead of `mul r0, (roughness, specular, ...)` | multiply the parameters as one vector and write them first: `float3(roughness, specular, metallic) * coeff.xyw` |
| `mov_sat r.xy`, `div r.xy`, `mad r.zw` for two different values | the source calculated them as one `float2`, see `oren_nayar` in `jacket.fx` |
| `mul r, x, (1 - t)` + `mad t, y` in another order | the order of the sum: `t * y + (1.0f - t) * x` |
| `mov r, l(1.0)` + `mad r, x, (1 - x)` where ours has the constant 1 | change the vector in steps: `n *= x; n.z += 1.0f - x;`, see `tangent_normal` in `body.fx` |
| `max r.yz, a, b` + `max r.x, ...` for a chain of maxima | the vector is changed in place: `d.xy = max(d.xy, d.yz); d.x = max(d.x, d.z);` |
| `mul r.zw, r.yyyw, r.yyyw` for two unrelated squares | write the power in steps and put the other square between them: `x2 = x * x; a = rough * rough; ... x2 * x2 * x` |
| two `mul` where ours has one `mul r.xyzw` | swap the operands of the single value: `ao * spec` instead of `spec * ao` |
| `mov r.w, l(1.0)` + `mul` by a vector of literals and another value | brackets around the division: `inside * ((x - low) / (high - low))`, see `region_weight` in `face.fx` |
| `mul` / `mad` / `mad` where ours has three `dp3` | write the matrix as a sum: `n.x * a + n.y * b + n.z * c`, see `add_normal` in `face.fx` |
| `discard` behind an `if_nz` block, but before most of the texture reads | the source has `discard` after the lighting, the compiler moves it up: `color = shade(IN); if (color.w <= limit) discard;`, see `hair.fx` |
| `lt` + `discard_nz` at the start, but the lighting has another order than ours | the same reason. If `discard` at the end does not help, try `if (x < limit) clip(-1.0f);` behind the last calculation: see `fancards.fx` |
| `mad r, -x, l(0.5), y` instead of `mad r, x, l(-0.5), y` | `y - x * 0.5f` instead of `y + x * -0.5f` |
| `ne r, x, l(0)` instead of `ne r, l(0), x` | `if (x != 0.0f)` instead of `if (x)` for a `float` |
| `add r.xyzw, uv.xyxy, offset.xzxw` for two coordinates | separate sums in an array that is filled before the loop, see `particle_color` in `hair.fx` |
| a whole block (texture read, one part of the light) comes before another one | swap the operands of the sum: the compiler calculates the right side first, also with `a += b` |
| all `exp` of a sum come before its first `mul` | store the values in variables, then add them: see `scatter_channel` in `skinbrdf.fx` |
| `max r1.w, x, 0` and later again `max r3.xy, r3.xy, 0` with the same value | the second one belongs to a `float2` that is calculated in another place, see `cosines` in `debug_cloth.fx` |
| `mul r.xyz, r.xyz, l(-1.0, 1.0, -1.0, 0)` after `normalize` | `n.xz = -n.xz;` |
| only the order of two `mov` before `store_uav_typed` | the value was one `float4` operation: `max(float4(a, 1.0f), float4(b, 1.0f))` |
| `mul r, x, l(0.25)` directly after the `max` of an angle, ours has the constant at the end | calculate the angles inside of the product: `max(dot(n, l), 0.0f) * 0.25f * max(dot(n, v), 0.0f)`. From variables the compiler moves the constant to the end, see `geometry` in `trophy_glass.fx` |
| `mul_sat o0.w` or `mov o0.w` before `ieq debug` | set `result.w` before the debug view, not in the `return` |
| the last `mul` of a light has its operands swapped | `albedo * light` instead of `light * albedo` |
| `if_z` with the same `mov` in both `else` | early `return` statements without an attribute give this too: `if (outside) return 1.0f;` |
| `mov` of one output between two `mul` of another one | that output is calculated in steps: `OUT.light = x * x; OUT.light.w *= 2.0f;` |
| `mul r, x.wxyz, a` + `movc r, c, r.yzwx, x` | `xyz` and `w` are separate variables, `w` comes first: see `ps_main` in `crowd_lightmap.fx` |
| `and r, r1, r0` instead of `and r, r0, r1` | swap the two conditions of `&&` |
| a constant differs in the last digit: `-0.42857146`, ours `-0.42857143` | the compiler calculates with literals more precisely than with variables: `x - x / 0.7f` instead of `x * (1.0f - 1.0f / 0.7f)` |
| `ld_aoffimmi_indexable(0,0,0)`, ours `ld_indexable` (also `gather4`, `ldms`, `sample`) | the source has an offset of zero: `Load(p, int2(0, 0))`, see `flatshadowblur.fx` |
| skinning: `mul`, `mad` row by row instead of all `mul` first | a loop over the four bones that adds to the three rows: `skin_matrix` in `zpass.fx` |
| a multiply-add for an alpha test comes before the `mul` of the result, an earlier test ends with `discard` | write the earlier test as `clip(-1.0f)`: see `ps_card` in `goalnet_shadow.fx` |
| `max` / `min` on four components for two texture reads | the source keeps two texture coordinates in one `float4` and clamps them together |
| `mad r, x, l(-0.8), l(1.0)`, ours `-x, l(0.8)` | `lerp(1.0f, 0.2f, x)` instead of `1.0f - 0.8f * x` |
| `min r, x, l(1.0)` for a value that cannot be negative | `saturate`, the compiler leaves out the lower limit |
| only `.x` and `.y` of a pair are swapped, everything else is equal | the order in which the variables are declared: see `particle` and `seed` in `fifaparticles_emit_cs.fx` |
| only a `mov r.xy, r.zwzz` is missing in ours, a value was read in two parts | the parts were joined to one `float4` and changed together: see the spray in `hdr_pitch.fx` |
| `max` + `max` with 0 where ours has only one | the constant is the first operand: `max(0.0f, x)`, see `giantflag.fx` |
| the same function needs `mul r, a, b` in one effect and `mul r, b, a` in another | write the operands as in the difference that is left, then check both: often one order is right for both |
| `table[register r0.w + 0]`, `+ 1`, `+ 2` after one `imul`, ours has an `imad` for every element | the table has two dimensions: `float4 table[6][3]` instead of `[18]`. The file only stores 18, the skeleton cannot know it: see `envcubemap_sh.fx` |
| loop counter and a sum are in swapped registers | every loop has its own `for (int i = ...)` instead of one shared `int i` |
| the first `or` joins other conditions than ours, the comparisons are equal | store the conditions in `bool` variables and change the order in which they are joined: see `ps_filter` in `envcubemap.fx` |
| a chain of masks starts to multiply later than ours (`movc r, l(0), l(1.0)` + `mul`) | the first steps select (`x == 0.0f ? 0.0f : mask`), the others multiply: see `ps_15tap_mask` in `lightmapgen_post.fx` |
| two constants stay separate (`mul r, l(0.001)` ... `mad r, l(0.1)`), ours has their product | one of the factors is an `int`: see `film_grain` in `combiner.fx` |
| `mad` + `movc` for `.x`, then for `.y`, ours handles both as one vector | the source uses separate `float` variables: see `EDGE_SEARCH` in `dofFXAA.fx` |
| `add r.xyz, eye, l(100.0, 0, 0, 0)` in one piece, ours splits it by component | calculate this sum before the other vector that uses `eye`: see `glare_envmap.fx` |
| `ine r, flag, 0` + `ieq r, r, 0`, ours `ieq r, flag, 0` | two `bool` variables: `if (a && b == false)` |
| `ge` + `movc r, l(0), l(1.0)`, ours `lt` + `and` | `x <= limit ? 0.0f : 1.0f` instead of `x > limit ? 1.0f : 0.0f` |
| loop with `mov r, l(-1)`, `break` and then `if_z r` | `return` out of a loop in a function, the rest of the function is in the `if_z` |
| `mul`, `add`, `mad`, `mad` for a sum of products, ours `dp4` | write the complete products: `a.x * sin(p.x) * m + a.y * sin(p.y) * m + ...`, see `lynxStreamers.fx` |
| values before a loop in another order | the compiler moves them out of the loop but keeps the order of the source. Calculate them earlier in the source |
| `ge r, x, 0` + `max` + `log` / `mul` / `exp` + `and` | `lit(NdotL, NdotH, power)`: see `wipe_diffcoeffenv.fx` |
| `ld_structured` with offsets 0, 16, 32, 36, 52, 68 instead of 0, 16, 32, 48, 64 | the arrays are read inside a loop, see "Ambient light" |
| a shorter shader matches with one operand order, the longer one with another | the common function is not written like the original yet: test it in all effects that use it, see `name_arc_uv` in `jersey.fx` |
| `mul r.xyzw, r, r` for a colour and an unrelated value | nothing to fix there: the colour was squared directly after the texture read, `float3 albedo = color * color;` |
| `ieq debug, 3` before the other debug bits | `if (debug == 3) ... else { ... }` instead of a second `if` at the end |
| texture reads or `mov` to the outputs in another order, whatever the source does | the order of the members in the output structure. The listing always shows the outputs sorted, the depth last: see `depthresolve.fx` |
| `mul r.xyw, pos, scale`, ours `mov r.w, z` | `pos *= scale;` instead of `pos.w * (z / pos.w)`, which is simplified to `z`: see `debugfont.fx` |
| a constant is off by one digit: `0.84000003` instead of `0.84`, `0.70000005` instead of `0.7` | it was calculated from a variable or parameter: `float f0 = 0.16f; ... 1.0f - f0` |
| the last `mul` of `pow(x, 5.0f)` has its operands swapped | write it out: `x2 * x2 * x` |
| `imul r.xyzw, index, l(3, 3, 3, 3)` for all bones at once, ours one or two at a time | multiply the vector: `uint4 texel = index * 3;` and give `texel.x` to the bone function: see `cs_faceskin.fx` |
| after an `if`, a matrix is split into `xyz` and a separate `w` | use directions with four numbers: `mul(float4(n, 0.0f), m)` instead of `mul(n, (float3x3)m)`: see `cs_simplecloth_anchor.fx` |
| all bones are loaded first, then calculated | copy each matrix into its own variable first |
| the rows of a matrix are finished one after the other instead of all in parallel | write it row by row: `m[i] = lerp(m[i], body[i], amount);` |
| `dcl_indexableTemp x0[11]`, ours `x0[12]` | the array gets its values in the declaration: `uint2x4 e[3] = { ... };`: see `BC7Encode.fx` |
| two `float3` of a structure are read separately, ours as one block of four | the index is written as `threadBase + 0` |
| a value is calculated or read again instead of kept | read the table at every call instead of using a local variable: see `cs_try_mode_1_10` in `BC6Encode.fx` |
| a variable that never changes is copied in every loop pass | it is given to a function as `inout`: see `limit_reached` in `DXTEncode.fx` |
| a comparison is inside of the loop, ours in front of it | it belongs to an `if`: `if (mode == 2) add = 1;` instead of `1 + (mode == 2)` |
| only the registers differ in a long chain of `if` with vectors | order of the variables, or an operation on the whole matrix instead of row by row: `q <<= 3;` |
| another `in` or `out` line | order, type or size in the structure, `centroid` / `nointerpolation`, or an output that is written only in one version |
| `same code, other resources or constant buffers` | a resource with another name is used, or the declarations were changed |
| `The original has 8 functions, ours 7` | two techniques use the same `compile` text, the original has two functions |

## Common patterns

| Assembly | HLSL |
|---|---|
| four `dp4` with register 0..3 | `mul(v, M)`; three `dp3`: `mul(v, (float3x3)M)` |
| `mul` / `mad` / `mad` / `mad` with register 1, 0, 2, 3 and `v.y`, `v.x`, `v.z`, `v.w` | `mul(M, v)` |
| the same with a second matrix instead of `v`, then `dp4` | `mul(v, mul(A, B))` |
| `dp3 x, x` + `rsq` + `mul` | `normalize` |
| `dp3 x, x` + `sqrt` | `length`; `dp2` for a `float2` |
| `mul r, a.zxy, b.yzx` + `mad a.yzx, b.zxy, -r` | `cross(a, b)` |
| `dp3` / `add r, r, r` / `mad` with `-r` | `reflect` |
| `add r, -a, b` + `mad t, r, a` | `lerp(a, b, t)`; `mul` + `mad` with `1 - t`: written out |
| `add` / `div l(1.0)` / `mul_sat` / `mad -2, 3` / `mul` / `mul` | `smoothstep` |
| `log` / `mul` / `exp` | `pow`, with <code>&#124;x&#124;</code>: `pow(abs(x), y)`. `pow` with 2 or 5 as literal becomes `mul` |
| `log` + `mul 0.6931472`, `mul 1.442695` + `exp` | natural `log`, `exp` |
| `sincos null, r, x` | `cos`; `sincos r, null, x`: `sin` |
| `mad` with `-0.0187293, 0.074261, -0.2121144, 1.5707288` | `acos` |
| `mad` with `0.0208351, -0.085133` | `atan`, `atan2` |
| `frc`, `round_ni` | `frac`, `floor` |
| `ge r, x, a` + `and r, 1.0` | `step(a, x)`; `lt` + `and 1.0`: a comparison used as number |
| `lt 0, x` / `lt x, 0` / `iadd` / `itof` | `sign` |
| `movc r, c, a, b` | `c ? a : b`, or a small `if` |
| `lt` + `discard_nz` | `clip` or `if (...) discard` |
| `deriv_rtx_coarse`, `deriv_rty_coarse` | `ddx`, `ddy`; the sum of both with <code>&#124;x&#124;</code>: `fwidth` |
| `ld_indexable` with `r.zw = 0` | `tex.Load(int3(pos, 0))` or `tex[uint2]`; `ldms`: multisampled |
| `sample_l`, `sample_b`, `sample_d` | `SampleLevel`, `SampleBias`, `SampleGrad` |
| `sample_c_lz`, `sample_c` | `SampleCmpLevelZero`, `SampleCmp` |
| `gather4`, `gather4_c` | `Gather`, `GatherCmp` |
| `sample_aoffimmi(1,2,0)` | offset: `Sample(s, uv, int2(1, 2))` |
| `resinfo` | `GetDimensions` |
| `and x, 7` / `ushr x, 3` | `% 8` and `/ 8` of a `uint`; `udiv`: other divisors |
| `imax x, -x` / `and` / `ineg` / `movc` with `0x80000000` | `%` or `/` of an `int` |
| `ishl r, x, 2` before an index | index into a matrix array |
| `sync_g_t`, `store_structured g0` | `GroupMemoryBarrierWithGroupSync()`, `groupshared` array |

## Lighting of characters and objects

The new lighting is physically based. Read `pbr_unskinned.fx` first (shortest complete version), then `accessory.fx`.

| Part | How it works |
|---|---|
| gamma | textures and colours are squared after reading |
| `coeffMap` | x = roughness, y = specular, z = ambient occlusion, w = metallic. Kit (`jersey`, `shorts`, `socks`): x = specular, y = weave pattern, z = roughness. Skin (`body`, `face`): x = smoothness, y = specular, z = curvature (inverted), w = ambient occlusion; `face` takes the occlusion from `specularScaleMap`. Hair: x or z = alpha (`hair_param_0.x`), y = amount of the original texture colour |
| `f0` | `lerp(0.16 * specular^2, albedo, metallic)` |
| sun | GGX distribution, Smith shadowing, Schlick fresnel; `sun_color.w` is the brightness |
| reflection | blurred cube map, level `sqrt(roughness) * 4`, `fix_cube_lookup` hides the seams |
| ambient light | `in_sh_data`: spherical harmonics, 9 values each for red, green and blue |
| `coverageMap` | shadow of the stadium, 14000 x 14000 units around the centre, layer 1, alpha channel to the power of 4 |
| `shadowMap` | shadow of the player on itself, 3 x 3 samples, `offsetsize` is the place of the player in the map |
| diffuse light | `jersey`, `shorts`, `socks`, `trophy`, `trophy_colored`: Disney (`burley` in `socks.fx`); `jacket`, `debug_cloth`: Oren-Nayar; the other finished effects and all `_lod` versions: plain `NdotL` |
| skin | `body`, `face`: `skin_brdf` or a polynomial (`skin_diffuse`) gives the light by angle and curvature. Red, green and blue have their own normal between the sharp and the soft one (`sssNormalFact`), the ambient light is filtered with `skin_indirect_brdf`, no metal. The `_lod` versions use the common lighting |
| face wrinkles | `wrinkleMask` has the face regions, `head_wrinkle_blend0..2` their strength |
| eye | the common lighting; `eye_generic_ambient` (second texture coordinates) darkens light and reflection, `eyeUV` moves left and right eye separately |
| hair | Kajiya-Kay: two highlights along the tangent, no cube map. Solid and transparent part are separate passes, the limit is alpha 196 / 255 (`hair_lod`: 32 / 255) |
| crowd | `crowd3d_*`: like `lod0` of `slc_character` without coverage map, light per spectator from the instance (w = sun). Only `lod0` of `crowd3d_body` and `crowd3d_jersey` has a normal map. `crowd3d_body` turns the heads to `focus_point` |
| glass | `trophy_glass`, `wipe_trophy_glass`: Blinn-Phong like `debug_cloth`, cube map also through the glass (`refraction_index`), sun from behind, `frame_buffer_texture` as picture behind the glass |
| `slc_character*` | `lod0`: FIFA 14 style (`keyLgt_param`, `envLgt_param`, `mtl_param`); `pbr_lod0`: sun and ambient light without reflections, `in_sh_data` has one entry per light probe |
| `debug_cloth` | older version: Blinn-Phong with exponential fresnel, `ps_4_1` |
| skin textures | `skinbrdf` writes them: light by angle and curvature, and the same as spherical harmonics bands |
| dirt | raises the roughness, lowers the specular and covers the weave of the fabric |
| `_lod` versions | the same without self shadow and with plain `NdotL`; one wrinkle layer instead of the blend |
| `debug` | bits: 1 on, 2 with albedo, 4 sun diffuse, 8 sun specular, 16 ambient, 32 reflection; 3 = only albedo |

**Ambient light.** There are two common versions. They give the same light, but the compiler reads the buffer in another
order (`shaderboot/debuglightprobes` has an order of its own, not solved yet):

| Offsets in `asm` | Used by | Source |
|---|---|---|
| 0, 16, 32, 36, 52, 68, 72, 88, 104 | objects, `env_*`, `slc_character*`, `debug_cloth`, `trophy*` (there 32 can come first) | copy r, g, b in one loop, then one sum per colour: `pbr_unskinned.fx` |
| 0, 36, 72, 16, 52, 88, 32, 68, 104 | characters, `ball` | one loop that adds all three colours: `accessory.fx`; filtered for skin: `body.fx` |

## Stadium

Every lit `env_*` effect has two techniques with the same vertex shader:

| Technique | Light |
|---|---|
| `textured` | light maps: `lmKeyLgtMap` (w = how much sun arrives), `lmAmbientMap` or `irradianceTexture`, then `tint_light` |
| `pbr` | `sh_ambient` and the sun without shadow |

The effects differ only in blocks that are added to this. Take the block from the smallest effect that has it:

| Block | Effect |
|---|---|
| light maps, alpha test | `env_Diff_Alpha.fx`; without light: `env_DiffOnly_Alpha.fx` |
| second texture, replaced colours | `env_Diff2_Alpha.fx`, `env_DiffColour.fx`, `env_DiffColourSub.fx` |
| `coeffMap`, highlight of the sun, glow | `env_DiffCoeff.fx` |
| normal map | `env_DiffBump.fx` |
| cube map | `env_DiffCoeffCubicEnv.fx`; simple version in `pbr`: `env_DiffCubicEnv.fx` |
| visibility from the vertex colour | `env_DiffWet.fx` |
| moving texture, pictures one after the other | `env_tanimScroll.fx`, `env_tanimFrame.fx` |

`coeffMap` is read in two ways: y is the inverted roughness in `textured` and the reflection in `pbr`, z is metallic or the specular power.

**Shadow on the pitch** (`PitchFlatShadowTiles`). All four stadium effects with this lookup match. Copy
`flat_shadow` from `env_Diff_flatshadow.fx`. Keep the vector comparison and the second `[branch]` together.

```hlsl
bool inside = !any(abs(pos) > halfSize);
[branch] if (inside)
{
    float2 offset = 0.0f;
    [branch] if (inside)
        offset = halfSize;
    pos += offset;
    // Look up the cell and sample the tiles here.
}
```

The compiler removes the inner branch and reuses the product from the bounds check for the `add`.
Adding `halfSize` directly produces a second multiplication inside a `mad`. Writing the condition as two
scalar comparisons joined by `||` can leave an empty branch. Keep `pos += offset` for the stadium effects.

For the pitch, the original `Grass`, `GrassDynamic` and `GrassExterior` shaders project all three coordinates
and add the XZ position to the offset with the position first. `hdr_pitch` and `hdr_pitchnoline` use the
input XZ directly with the offset first, inside the `!bakingLightprobe` branch. Check each complete effect separately.

## Pitch and grass

`hdr_pitch*` draws the ground, `Grass*` the blades. In `Grass*` the light, irradiance and coverage maps are 14000 units wide:
`uv = pos.zx / 14000.0f + 0.5f` (sometimes written as `(pos.zx + 7000.0f) / 14000.0f`, the code differs).

- The pixel shaders of `Grass`, `GrassDynamic` and `GrassExterior` are the same code. `GrassExterior` has no pitch lines in `basic`,
  the `Alpha` techniques only add the fade in `result.w`. The vertex shaders differ in one block:
  foot prints (`GrassDynamic`) or the coverage map and `NetDimensions` (`GrassExterior`). `GrassDynamic` calculates the distance fade after
  the blade is turned, the others before it.
- The `PBR` techniques read the pitch lines from `.y` of `tpitchlines` and the dirt from `.z` of `tmow`, the others from `.x` and `.w`.
- Spray of the referee: `spray_amount` with the structures `SPRAY_CONSTANTS` and `SPRAY_LINE`, same code in all five effects.
  Colour and amount are one `float4` that is squared at once: `spray *= spray;`. Separate variables give one `mov` less.
- `hdr_pitchnoline` has no normal map, no pitch lines and no dirt.

## Light maps and cube maps

`lightmapgen_*` draw into the light map: the position of a vertex is its light map uv. The FIFA 14 files are a good start, but in FIFA 16 the
light maps store square roots, the smallest alpha is `1 / 255` (`*_final` subtracts it again), and every light also exists as `*_normalmap`,
which writes how much light arrives from three directions (`directions`, the second one is not symmetric in the original).

- `lightmapgen_dir` and `lightmapgen_spot` have the same shadow filter as FIFA 14, but read it with `Gather` in pairs of rows (`shadow_rows`).
  `lightmapgen_final` and `covmap_lmgfinal` are the same shader.
- The original has mistakes, keep them: `max(1 - d * d, 0) * w` in `lightmapgen_point`, the length of a normalized vector in
  `lightmapgen_spot`, `length(a * b)` instead of a cross product in `envcubemap_sh`.
- `envcubemap` filters the environment with the GGX samples of the Unreal Engine 4 (`hammersley`, `importance_sample_ggx`) from a dual paraboloid map.
- `envcubemap_sh` writes the light probe that the lighting effects read as `in_sh_data`. Its last field (`unused` there) is the sum of the solid angles.

## Post processing

Nearly every effect starts with the same full screen quad (`xy` = position, `zw` = uv). Some effects are known algorithms, which helps to name things:

| Effect | Algorithm |
|---|---|
| `ssao_fb` | horizon based ambient occlusion (NVIDIA) with a blur that respects the depth. `ssao` is a simple version with 64 points |
| `dofFXAA` | FXAA 3.11 |
| `motionblur` | reconstruction filter with velocity tiles (McGuire). `cs_motionblur` calculates the same tiles in a compute shader |
| `combiner` | distortion, exposure, bloom, tone mapping, colour cube, rain, grain and vignette in one shader, selected with `CombinerFlags0` |
| `pointbokeh`, `cs_dof` | depth of field: blur size (`blur_size`), smallest and largest blur per tile |

- Several samples of 2 x 2 pixels are read with `Load` and `pixel * 2 + int2(x, y)`, no longer with uv from the vertex shader. The uv are still there.
- `return` in an entry function gives `ret` + `endif`, `return` in a helper function gives `else`. `motionblur` therefore repeats the code.

## Engine

The effects of `shaderboot/` are used for menus, videos, text and debug views. Most are the FIFA 14 ones without the stereo 3D part.
`depthresolve` turns pictures with several samples per pixel into normal ones. `debuglightprobes` draws a sphere with the light of a probe, once as
the game calculates it and once with 512 samples as reference, so it contains the lighting functions in their shortest form.

## Cloth and face

| Effect | Task |
|---|---|
| `cs_faceskin` | moves the face with six bones per vertex |
| `cs_facenormal`, `cs_vertexnormal` | normal of every face, then the sum of the faces around a vertex |
| `cs_facecombine` | writes position, normal and tangent into a vertex buffer |
| `cs_simplecloth_wrapping` | one bone per triangle of the simulated cloth |
| `cs_simplecloth` | moves the visible cloth with these bones, four per vertex |
| `cs_simplecloth_anchor` | the same, blended with the bones of the body |

A matrix in a `StructuredBuffer` that is read as three numbers at 0, 12, 24 and 36 is a `float3x4` or a `row_major float4x3`. Both have the same
layout, the order of the instructions tells which one fits.

## Texture encoders

| Effect | Task |
|---|---|
| `DXTEncode` | BC1 to BC5, one thread per block. The settings of `Params` turn on more and more expensive searches |
| `BC6Encode` | HDR colours. `TryModeG10` and `TryModeLE10` search the best mode and partition, `Encode` writes the block |
| `BC7Encode` | colours with alpha, eight modes. `TryMode*` search, `Encode` writes the block |

`BC6Encode` and `BC7Encode` are Microsoft's encoders from DirectXTex (MIT License) with small changes. The published version compiles most thread
barriers only with `REF_DEVICE`, which explains why they are missing here. `DXTEncode` has two mistakes of the original: the search for smaller
values subtracts red instead of `g_extendSearch_Min`, and the largest value of a BC4 block is not stored.

## Particles

Most `lynx*` effects are the FIFA 14 ones with a new pixel shader. Except for `lynxCombine` and `lynx_quad_novfetch` they have one function
`particle_color` with some of these parts, in this order:
focus blur (also selects the mip level), test against `depthTexture`, light, `bUseZFeather`, fade near the camera. The test for an alpha of
exactly 0 is `clip(-1.0f)`, the others are plain `clip`. The colours of `vColorRamp` are stored as blue, green, red.

`confetti*` and `skyfireworks_*` are the older form: no focus blur, depth from `gProjectionXform` instead of `gCameraInfo`, light in the vertex
shader. The eleven effects only have five different shaders: `confetticannon_smoke` and all `skyfireworks_*` have the same code,
`confetticannon_one_color` adds the custom colours, `confettiloop` also the darkening by the sun.

**GPU particle update** (`fifaparticles_update_cs.fx`). The first two particle loads use `xwzy` and `xywz`.
If they change, check how the update function returns its results before rearranging the loads.

- Keep velocity and remaining life together in a local `float4`. Return life from `update` and store it in `particle.velocity.w` in the caller. New particles return their initial life immediately.
- Keep position local through the child loop, then write position and assign velocity X, Y and Z separately. A single `.xyz` assignment changes register allocation.
- Both drawing paths use `s * right` and `c * up`. Reversing the factors changes four instructions.
- The path with several instances calculates the rotation before the visibility test, the path with one instance after it.
- Children are written in the order position, time, velocity. The visibility test is a `return` out of the loop over the six planes.

## Code to reuse

| Need | Take it from |
|---|---|
| full screen pass, vignette | `vignette.fx` |
| blur with a `uniform` switch, 2 x 2 downsample, weighted sum of textures | `bloom.fx` |
| compute shader, parallel sum in `groupshared` memory, structured buffer | `autoexp_reduce.fx` |
| texture copy in a compute shader | `CopyTexture.fx` |
| block compression BC1 to BC7 | `DXTEncode.fx`, `BC6Encode.fx`, `BC7Encode.fx` |
| `float` to half float and back without `f32tof16` | `BC6Encode.fx` |
| moving vertices with bones in a compute shader, writing a vertex buffer | `cs_simplecloth.fx`, `cs_faceskin.fx` |
| normals from the faces around a vertex | `cs_facenormal.fx`, `cs_vertexnormal.fx` |
| shadow cards: matrix arrays, height ranges | `flatshadow_unskinned_noninstanced_static.fx` |
| shadow cards with instances, own matrix per instance, skinning, transparency | `flatshadow_*.fx` |
| shadow map: skinning with four or six bones, pulled jersey, hair, depth bias | `shadowmap.fx` |
| particles (`lynx*`): focus blur, test against the depth buffer, soft edges, light through the particle, ramps for colour and size, animated texture | `lynx.fx`, shortest: `lynxSimple.fx` |
| particles: camera motion, weather map, flares, beam, ribbon, streamers | `lynxRain.fx`, `lynxGlare.fx`, `lynxVbeam.fx`, `lynxRibbon.fx`, `lynxStreamers.fx` |
| particles of the older form, light per vertex | `confetticannon_smoke.fx`, `confettiloop.fx` |
| smaller particle layer onto the full picture, by depth | `lynxCombine.fx` |
| particles on the GPU: structures of the buffers, random numbers, emission, drawing | `fifaparticles_emit_cs.fx`, `fifaparticles.fx`, rain: `gpurain*.fx` |
| depth and normals only, skinning with `Joint` constants in a loop | `zpass.fx`, `normalspass.fx` |
| blur inside of the cards of a texture, box filter, filter width by distance and shadow | `flatshadowblur.fx` |
| `View` and `Projection` matrix | `shaderboot/vertex.fx`, `mul(World, position)`: `shaderboot/adaptYuvShader.fx` |
| pictures with several samples per pixel, FMask (EQAA) | `shaderboot/depthresolve.fx`, `lumbloom_eqaa.fx` |
| text from a distance texture with outline, video colours to RGB | `shaderboot/debugfont.fx`, `shaderboot/adaptYuvShader.fx` |
| ambient light, skin and highlight without anything else | `shaderboot/debuglightprobes.fx` |
| complete lighting, normal map, two sided | `pbr_unskinned.fx` |
| the same with `coeffMap`, skinning with `Joint` constants | `goalpost.fx` |
| the same with `World` matrix, overlay colour, alpha test, scrolling texture | `wipe_trophy.fx` |
| character lighting: skinning from `SkinningTexture`, self shadow, bench shadow, occlusion near the ground, fade | `accessory.fx` |
| three custom colours, dirt | `shoe.fx` |
| rough fabric (Oren-Nayar), silhouette and simulated cloth techniques, FIFA 14 style lighting | `jacket.fx` |
| Disney diffuse, fabric weave as detail normal (`combine_normals`), dry and wet occlusion, shadow point moved along the normal | `socks.fx` |
| six bones per vertex, wrinkles that follow the twist of the body, crest and numbers, darker inside of the cloth | `shorts.fx` |
| back numbers, name on an arc, pulled cloth with height map, Beckmann highlight | `jersey.fx` |
| skin | `body.fx`; the common lighting with skin textures: `body_lod.fx` |
| skin without dirt, face wrinkles, vertices without skinning (`basic_face_recalc`) | `face.fx` |
| one bone per vertex, coloured occlusion, second cube map | `eye.fx` |
| object with self shadow | `ball.fx` |
| object with Disney diffuse, overlay and tint colour | `trophy.fx`, with three custom colours: `trophy_colored.fx` |
| refraction, screen picture behind the object, focus amount for both `dof_mode` | `trophy_glass.fx` |
| hair, colour overlay, focus amount (`dof_coeff_phy`), tint by distance and height, upsampled particle layer, linear depth | `hair.fx` |
| characters with their own place, rotation and light probe; FIFA 14 style reflection with `envDiffuseTexture` | `slc_character.fx`, with skinning: `slc_character_skinned.fx` |
| crowd: colour and uv offset per spectator, height variation, bone that turns to a point | `crowd3d_body.fx` |
| one point per vertex into a map (`SV_VertexID`), depth test in the pixel shader | `crowd_lightgrab.fx`, `crowd_seatsdepth.fx` |
| light of the pitch on an object (`coverageMap` or `tlightmap` layers) | `linflag.fx`, with radiosity: `Grass.fx` |
| cloth that lets light through | `giantflag.fx`; flag that moves in the vertex shader: `flag.fx`, `pole.fx` |
| net and ropes, lines that stay as wide as a pixel | `goalnet.fx` |
| ground with light maps, snow, dirt, spray and pitch lines | `hdr_pitch.fx` |
| lines, circles and arcs without a texture | `fieldlines.fx` |
| sky texture with latitude and longitude | `skydome.fx` |
| small filters for a map: blur, shrink, smallest of 2 x 2 | `grasscoveragemap.fx` |
| light maps: sun and spot light with shadow filter (`Gather`), point and area lights | `lightmapgen_dir.fx`, `lightmapgen_spot.fx`, `lightmapgen_point.fx`, `lightmapgen_area.fx` |
| blur that stops at empty texels, filling empty texels, RGBM | `lightmapgen_post.fx` |
| importance sampling (GGX), dual paraboloid map, longitude and latitude | `envcubemap.fx` |
| cube map to spherical harmonics, compute shader with structured buffers | `envcubemap_sh.fx` |
| tone mapping, film grain, colour cube, several effects behind flags | `combiner.fx` |
| filters with 7, 9 and 15 samples, 2 x 2 and 4 x 4 downsample | `resample.fx` |
| minimum, maximum or longest value of a tile with `groupshared` memory | `cs_dof.fx`, `cs_motionblur.fx` |
| velocity of skinned characters, two bone textures | `character_motionblur.fx` |
| position in view space from the depth buffer | `depthcolourcube.fx`, `ssao.fx` |
| object in the hand of a skinned character, bit mask per instance | `fancards.fx` |
| light map of the pitch (`tlightmap`), decals on the pitch | `wearmap.fx` |
| compute shader that fills a texture, integral with a loop | `skinbrdf.fx` |
| light maps of the stadium | see "Stadium" |
| scrolling adboard with fade and glow, mip map level from `ddx` / `ddy` | `env_PowerRing.fx`, `env_PowerRingGlow.fx` |
| LED boards: picture with LED pattern | `adboarddigitalambient.fx`, `jumbotron.fx` |
| overlay blend with a colour, vertex colour, complete FIFA 14 style lighting | `wipe_recolor.fx`, `wipe_diffcoeffenv.fx`, with normal map: `wipe_diffcoeffenvbump.fx` |
| any of these without self shadow | `*_lod.fx`; without normal map: `shoe_lod.fx` |

144 effects have the same name as a finished FIFA 14 effect. Read that source first: parameters with the same name usually have the same
meaning, and helper functions are often similar. The lighting of characters and objects is new, do not expect the same code.

## Who works on what

| Family | Effects | Files | Instructions | Who |
|---|---|---|---|---|
| characters | `accessory*` `body*` `eye*` `face*` `hair*` `jacket*` `jersey*` `shoe*` `shorts*` `socks*` `slc_character*` `skinbrdf` `pbr_unskinned` `wearmap` `debug_cloth` | 26 | 18023 | finished |
| cloth and face (compute) | `cs_simplecloth*` `cs_face*` `cs_vertexnormal` | 7 | 492 | finished |
| trophies | `trophy*` `wipe_trophy*` | 5 | 1586 | finished |
| stadium | `env_*` | 33 | 5970 | finished |
| ad boards, screens | `adboard*` `jumbotron` | 5 | 694 | finished |
| crowd | `crowd*` `fancards` | 9 | 1825 | finished |
| pitch and objects | `Grass*` `grasscoveragemap` `hdr_pitch*` `fieldlines` `weathermap` `ball` `goalnet` `goalpost` `pole` `flag` `giantflag` `linpole` `linflag` `skydome` | 18 | 5609 | finished |
| shadows, depth | `flatshadow*` `goal*_shadow*` `shadowmap` `zpass*` `normalspass` `depth_mrt` | 20 | 3392 | finished |
| particles | `lynx*` `raindrops` `gpurain*` `fifaparticles*` | 27 | 8925 | finished |
| confetti, fireworks | `confetti*` `skyfireworks*` | 11 | 4024 | finished |
| light | `lightmapgen_*` `covmap*` `lightprobes_lightrig` `envcubemap*` `earadiositydebug` | 16 | 3524 | finished |
| post processing | `autoexp*` `bloom` `lumbloom*` `colourcube` `combiner` `vignette` `dof*` `cs_dof` `motionblur` `character_motionblur` `cs_motionblur` `final` `resample*` `rectilineardistortion` `glare_*` `missingblue` `uvoffset` `texcomp*` `depthcolourcube` `pointbokeh` `ssao*` `boom_camera` `simplecolor` `normaldebug` | 32 | 5218 | finished |
| transitions | `wipe_*` (without trophies) | 6 | 444 | finished |
| texture tools (compute) | `BC6Encode` `BC7Encode` `DXTEncode` `CopyTexture` | 4 | 10228 | finished |
| engine | `shaderboot/*` | 17 | 1541 | finished |
