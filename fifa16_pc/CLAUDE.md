# FIFA 16 PC (DirectX 11)

236 effects with 870 shaders, 641 of them different. The general workflow and rules are in the `CLAUDE.md` of the repository root.

- The `.fxo` is EA's own container ("RSF"). The shaders inside are normal DirectX 11 code (mostly shader model 5.0) without reflection.
  Names, constant buffers, default values, states and techniques are stored in tables around them.
- **We write the same notation as for FIFA 14** (`technique`, `pass`, `compile`, `sampler_state`, DX9 state names).
  `fxc` cannot write the container, so `tools/rsf.py` reads the declarations, lets the compiler build every shader and writes the file.
- Compiler: `D3DCompiler_47.dll`, part of Windows, default flags, column-major matrices. FIFA 14's version 43 gives other code.
  Version 46, which the game ships, gave the same code as 47 for every shader we rebuilt. If a finished file does not match on your PC, compare the DLL versions.
- The tool was checked with all originals: a skeleton combined with the original shaders gives the identical file for all 236 effects, and
  the generated inputs, outputs and registers are right for all 870 shaders. If something differs, it is in the code you wrote.

Header of a finished file:
```
// bloom.fx
// build: tools/fxtool.py build (D3DCompiler_47) - output is byte-identical to the FIFA 16 .fxo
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
| `-0.0` where the original has `0` | a negative number was multiplied by 0: choose the vector with `?:` instead of multiplying with a direction |
| `add -0.5` + `add x, x` where ours has `mad x, 2.0, -1.0` | `(x - 0.5f) * 2.0f` instead of `x * 2.0f - 1.0f` |
| a value is calculated much earlier than in ours | calculate it in the caller and pass it to the function, or move the statement |
| `loop` where the original has the repeated code | `[unroll] for (...)`. Loops with texture reads stay loops without it |
| `movc` where the original has `if_nz` ... `else` | `[branch] if (...)`; without the attribute small branches are flattened |
| `div r, l(1.0), x` + `mul` instead of one `div` | store `1.0f / x` in a variable |
| other registers or order, same instructions | change the statement order |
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

## Code to reuse

| Need | Take it from |
|---|---|
| full screen pass, vignette | `vignette.fx` |
| blur with a `uniform` switch, 2 x 2 downsample, weighted sum of textures | `bloom.fx` |
| compute shader, parallel sum in `groupshared` memory, structured buffer | `autoexp_reduce.fx` |
| texture copy in a compute shader | `CopyTexture.fx` |
| shadow cards: matrix arrays, height ranges | `flatshadow_unskinned_noninstanced_static.fx` |
| `View` and `Projection` matrix | `shaderboot/vertex.fx` |

144 effects have the same name as a finished FIFA 14 effect. Read that source first: parameters with the same name usually have the same
meaning, and helper functions are often similar. The lighting of characters and objects is new, do not expect the same code.

## Who works on what

| Family | Effects | Files | Instructions | Who |
|---|---|---|---|---|
| characters | `accessory*` `body*` `eye*` `face*` `hair*` `jacket*` `jersey*` `shoe*` `shorts*` `socks*` `slc_character*` `skinbrdf` `pbr_unskinned` `wearmap` `debug_cloth` | 26 | 18023 | |
| cloth and face (compute) | `cs_simplecloth*` `cs_face*` `cs_vertexnormal` | 7 | 492 | |
| trophies | `trophy*` `wipe_trophy*` | 5 | 1586 | |
| stadium | `env_*` | 33 | 5970 | |
| ad boards, screens | `adboard*` `jumbotron` | 5 | 694 | |
| crowd | `crowd*` `fancards` | 9 | 1825 | |
| pitch and objects | `Grass*` `grasscoveragemap` `hdr_pitch*` `fieldlines` `weathermap` `ball` `goalnet` `goalpost` `pole` `flag` `giantflag` `linpole` `linflag` `skydome` | 18 | 5609 | |
| shadows, depth | `flatshadow*` `goal*_shadow*` `shadowmap` `zpass*` `normalspass` `depth_mrt` | 20 | 3392 | |
| particles | `lynx*` `raindrops` `gpurain*` `fifaparticles*` | 27 | 8925 | |
| confetti, fireworks | `confetti*` `skyfireworks*` | 11 | 4024 | |
| light | `lightmapgen_*` `covmap*` `lightprobes_lightrig` `envcubemap*` `earadiositydebug` | 16 | 3524 | |
| post processing | `autoexp*` `bloom` `lumbloom*` `colourcube` `combiner` `vignette` `dof*` `cs_dof` `motionblur` `character_motionblur` `cs_motionblur` `final` `resample*` `rectilineardistortion` `glare_*` `missingblue` `uvoffset` `texcomp*` `depthcolourcube` `pointbokeh` `ssao*` `boom_camera` `simplecolor` `normaldebug` | 32 | 5218 | |
| transitions | `wipe_*` (without trophies) | 6 | 444 | |
| texture tools (compute) | `BC6Encode` `BC7Encode` `DXTEncode` `CopyTexture` | 4 | 10228 | |
| engine | `shaderboot/*` | 17 | 1541 | |
