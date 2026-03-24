# Backend Heuristics LLVM Plugin

This project builds an LLVM backend plugin and a small set of helper scripts for
building, comparing, and running generated assembly.

Source files:

- `RegisterAllocationPass.cpp`
- `InstructionSelectionPass.cpp`
- `InstructionSchedulingPass.cpp`

## 1. Build Instructions

```bash
bash scripts/build_plugin.sh
```

## 2. Execution Instructions

The bundled sample input is `samples/backend_demo.ll`.

```bash
bash scripts/run_plugin.sh
```

Custom input and output paths:

```bash
bash scripts/run_plugin.sh /path/to/input.ll /path/to/output.s
```

Default output: `build/backend_demo.s`

## 3. Compare Baseline vs Plugin Output

```bash
bash scripts/compare_outputs.sh
```

Custom input and output directory:

```bash
bash scripts/compare_outputs.sh /path/to/input.ll /path/to/output-dir
```

Outputs:

- `build/compare/baseline.s`
- `build/compare/plugin.s`
- `build/compare/diff.txt`

## 4. Run Both Generated Assembly Files

This compiles the generated assembly into two separate executables and runs both:

```bash
bash scripts/run_assembly_outputs.sh
```

It also prints:

- baseline and plugin return values
- binary size in bytes
- average runtime in nanoseconds
- size and runtime deltas

Custom input and working directory:

```bash
bash scripts/run_assembly_outputs.sh /path/to/input.ll /path/to/work-dir
```

Custom iteration count for runtime averaging:

```bash
RUN_ITERATIONS=5000 bash scripts/run_assembly_outputs.sh
```

Outputs:

- `build/run/compare/baseline.s`
- `build/run/compare/plugin.s`
- `build/run/compare/diff.txt`
- `build/run/bin/baseline`
- `build/run/bin/plugin`

## 5. Notes

- `backend-regalloc` currently selects LLVM's `basic` allocator.
- `InstructionSelectionPass.cpp` and `InstructionSchedulingPass.cpp` are built and registered, but not yet inserted into the active `llc` pipeline.
- Additional rationale is in `Learning.md`.
- A current repo summary for future agents is in `context.md`.
