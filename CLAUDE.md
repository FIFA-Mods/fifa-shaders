# FIFA shader reconstruction

We turn the compiled effects of FIFA games (`.fxo`) back into readable HLSL (`.fx`).
This file is for people and for Claude Code (which loads it automatically). It contains what is common to all games.

| Game | Format | Compiler | Status | Guide |
|---|---|---|---|---|
| FIFA 14 PC | DirectX 9 effect (`fx_2_0`) | `D3DCompiler_43.dll` | finished, 177 effects | `fifa14_pc/CLAUDE.md` |
| FIFA 16 PC | EA's own container (RSF) with DirectX 11 shaders | `D3DCompiler_47.dll` | in progress, 236 effects | `fifa16_pc/CLAUDE.md` |

**Read the guide of your game before you start.** It has the notation, the meaning of the differences, the known patterns, the code to
reuse and the list of who works on what.

**Definition of done:** the `.fx` compiles to a file that is **byte-identical** to the original `.fxo`.
The only proof is this output, nothing else counts:

```
> python tools/fxtool.py compare fifa16_pc/bloom
IDENTICAL FILE: bloom.fx == bloom.fxo (18512 bytes)
```

## Setup

- Windows, Python 3.8 or newer (no packages needed).
- The compiler DLL of the game, see its guide. Never use another version than the one in the table above.

Check the setup with `python tools/fxtool.py status`. It must list the finished shaders as byte-identical.

## Repository

| Path | Content |
|---|---|
| `original_files/<game>/...` | original `.fxo` files, **never change them** |
| `<game>/...` | our `.fx` files, same relative path and name as the original, and the guide of the game |
| `tools/fxtool.py` | all commands: inspect, compile, compare; contains the FIFA 14 format |
| `tools/rsf.py` | the FIFA 16 format, used by `fxtool.py` |
| `scratch/` | your experiments, ignored by git |

## Tool

Run from the repository root. `NAME` is an effect with its game, for example `fifa16_pc/ball` or `fifa16_pc/shaderboot/texture`.
The game can be left out if only one game has the effect.

| Command | Use |
|---|---|
| `status [GAME]` | progress, and the remaining effects sorted by size |
| `similar NAME` | closest other effects of the game, which of them already have source, and the same effect in another game |
| `skeleton NAME` | creates the `.fx`: all parameters, samplers, states and techniques, with stub functions |
| `asm NAME [filter]` | registers and instructions of every unique shader; filter for example `PixelShader` |
| `dump NAME -noasm` | parameters, annotations, sampler states, pass states |
| `compare NAME [-q]` | compile and compare; `-q` hides the instruction diff |

## Workflow

1. **Claim** the effect (see "Working together"), then run `similar NAME`. Effects come in families. Start from the closest
   solved one and read its source first: most of the code is usually already there.
2. **`skeleton NAME`**. Compare it once: the declarations must match. Do not retype or reorder this part.
3. **`asm NAME`**. One HLSL function per unique shader. The skeleton comments say which techniques use which function.
4. **Vertex shader first.** It is short and defines the interpolators that the pixel shader reads.
5. **Pixel shader.** Translate the assembly block by block into normal HLSL, using the real parameter names.
   Understand what a block does and write that (`normalize`, `lerp`, `reflect`), not one line per instruction.
6. **`compare NAME`** and fix in this order: wrong or missing logic, then instruction count, then order, then operands.
   The compiler keeps a lot of the source structure. Use the differences as evidence instead of guessing.
7. **Clean up** (see "Style") and compare again. Every edit except comments and renames can break the match.

Test several ideas at once instead of one after another. Save as `scratch/try.py` and run `python scratch/try.py`:

```python
import sys; sys.path.insert(0, 'tools')
import fxtool

A = 'float3 H = normalize(L + V);'
fxtool.try_variants('fifa16_pc/ball', {
    'swap':  [(A, 'float3 H = normalize(V + L);')],
    'split': [(A, 'float3 H = L + V;\n    H = normalize(H);')],
}, 'basic/P0/PixelShader')
```

It prints the number of differing lines for each variant (0 = identical) and the diff of the best one. Every old text must occur
exactly once in the file. Test edits in pairs too: sometimes each of two needed edits alone makes the result worse.
When only the statement order is open, generate the variants with `itertools.permutations` and stop after a time limit.

## Rules

1. **One self-contained `.fx` per effect.** No `#include`, no `#if` switches for variants, even if code is repeated.
   Shared code can be moved to include files later, when everything is done.
2. **Real HLSL only.** No `asm { }` blocks and no embedded bytecode.
3. **Never change names that exist in the `.fxo`**: parameters, textures, samplers, techniques, passes, semantics, annotations.
   Keep unused parameters too.
4. **Only claim what was checked.** Write "byte-identical" in the header only after `compare` printed `IDENTICAL FILE`.
5. **Comments state facts visible in the code.** If a meaning is a guess, say so or leave it out.
6. **Do not change the compiler, the flags or the comparison** to get a match.

## Style

- 4 spaces, `float` literals with `f`, states and types as in the finished files.
- Header: file name in the first line, build line of the game's guide in the second. The skeleton writes both, add
  "output is byte-identical" once it matches.
- Entry points: `vs_main` / `ps_main`, or a descriptive name if there are several (`vs_skinned`, `ps_fade`).
- Function and variable names are ours to choose. Prefer names already used in the finished files.
- Short comments for things that are not obvious: texture channel use, meaning of parameter components, units.
- Derived constants as expressions if the origin is clear (`1.0f / 1280.0f`), otherwise the plain number.

## Working together

Everybody has write access and pushes directly to `main`. The tool does the review: a file matches or it does not.

1. **Claim a family:** `git pull`, write your name into a free row of the table in the game's guide, commit and push that right away.
   Take whole families, not single files: solving the first one solves most of the others. Clear your name if you stop.
2. **Work on it.** Every effect is its own file, so people do not get in each other's way.
3. **Push:** run `python tools/fxtool.py status` and commit only files it lists as byte-identical, unfinished ones stay local.
   Then `git pull --rebase --autostash` and `git push`. Never force-push.

- **Only byte-identical files go to `main`.** Push often, a finished file does not have to wait for its family.
- **Stuck on the last lines?** Push the unfinished file to your own branch and ask the others: a second pair of eyes often finds it.
- **`tools/` is used by everybody.** Tell the others before you change it, and run `status` for all games afterwards.
- **Share what you learn.** If you find a new pattern or trick, add it to the tables in the game's guide.

## For Claude Code

- Read the guide of the game first (`fifa14_pc/CLAUDE.md` or `fifa16_pc/CLAUDE.md`).
- Before starting an effect, check the "Who" column there. If the family belongs to somebody else, tell your user first.
- Follow the workflow in order. Start with `similar` and read the closest finished source before you write code.
- Run `compare` after every change and base decisions on its output. Report the real result, including the number of differing lines.
- Use `try_variants` with many ideas per run when only order or operands differ.
- Keep experiments in `scratch/`. Do not touch `original_files/` or finished shaders of other families.
- Do not commit or push unless your user asks for it, and never force-push.
