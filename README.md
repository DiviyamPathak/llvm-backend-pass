# Backend Heuristics LLVM Plugin

This project builds a loadable LLVM backend plugin plus a few helper scripts for:

- building the plugin
- running `llc` with and without the plugin
- diffing generated assembly
- compiling the resulting assembly into runnable binaries

The repository is aimed at experimenting with backend heuristics around register
allocation, instruction selection, and instruction scheduling.

## What This Plugin Currently Does

Today, the only plugin behavior that affects generated code is the custom
register-allocator selector:

```bash
-load build/libBackendHeuristicsPlugin.so -regalloc=backend-regalloc
```

That selector is currently registered as an alias to LLVM's built-in `basic`
register allocator. So the visible assembly difference comes from choosing
`basic` instead of LLVM's default allocator, not from a custom allocation
algorithm implemented in this repository.

The instruction-selection and instruction-scheduling passes build and register
successfully, but they are not yet inserted into the active `llc` backend
pipeline, so they do not execute during normal runs.

## Repository Layout

- `RegisterAllocationPass.cpp`: defines a `MachineFunctionPass` for register
  allocation analysis and registers the public allocator name
  `backend-regalloc`
- `InstructionSelectionPass.cpp`: defines a backend instruction-selection
  inspection pass
- `InstructionSchedulingPass.cpp`: defines a backend instruction-scheduling
  inspection pass and exposes the plugin pass-registration entry point
- `scripts/build_plugin.sh`: configures and builds the shared plugin
- `scripts/run_plugin.sh`: emits assembly with the plugin loaded
- `scripts/compare_outputs.sh`: compares baseline vs plugin assembly
- `scripts/run_assembly_outputs.sh`: builds runnable binaries from both
  assembly outputs and reports simple size/runtime metrics
- `samples/backend_demo.ll`: sample LLVM IR input
- `samples/backend_demo_driver.c`: small C driver used to link and run the
  generated assembly

## Requirements

- LLVM tools installed locally, especially `llc`
- CMake
- a C++ compiler supported by your LLVM installation
- `clang` or `cc` if you want to build and run executables from the generated
  assembly

## Build

```bash
bash scripts/build_plugin.sh
```

Expected output:

```bash
build/libBackendHeuristicsPlugin.so
```

## Usage

### 1. Generate Assembly With The Plugin

Uses the bundled sample IR by default:

```bash
bash scripts/run_plugin.sh
```

Custom input and output paths:

```bash
bash scripts/run_plugin.sh /path/to/input.ll /path/to/output.s
```

Default output:

```bash
build/backend_demo.s
```

What it runs under the hood:

```bash
llc -march=x86-64 -filetype=asm \
  -load build/libBackendHeuristicsPlugin.so \
  -regalloc=backend-regalloc \
  samples/backend_demo.ll \
  -o build/backend_demo.s
```

### 2. Compare Baseline vs Plugin Output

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

### 3. Build and Run Both Assembly Outputs

This generates baseline and plugin assembly, links each one with the sample
driver, then runs both executables.

```bash
bash scripts/run_assembly_outputs.sh
```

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

The script also prints:

- program output from baseline and plugin executables
- whether both outputs match
- binary sizes
- average runtime in nanoseconds
- deltas for size and runtime

## Architecture

### High-Level Flow

1. `scripts/build_plugin.sh` builds `libBackendHeuristicsPlugin.so`.
2. `llc -load ...` dynamically loads that shared library.
3. Plugin registration code makes LLVM aware of custom backend pass names and
   allocator aliases.
4. `llc` runs its normal backend pipeline for the chosen target.
5. Only plugin components that are actually wired into that pipeline execute.

### Pass Roles

#### RegisterAllocationPass.cpp

This file contains two distinct pieces:

- `BackendHeuristicRegAlloc`, a `MachineFunctionPass` that scans machine
  instructions and logs potential zeroing idioms
- `RegisterRegAlloc("backend-regalloc", ...)`, which registers the public
  allocator choice `backend-regalloc`

Important detail: `backend-regalloc` currently points to
`createBasicRegisterAllocator`, which is LLVM's built-in basic allocator. That
means selecting `-regalloc=backend-regalloc` does affect backend code
generation, but it does so by choosing LLVM's existing allocator, not by
running the custom `BackendHeuristicRegAlloc` pass implementation.

#### InstructionSelectionPass.cpp

Defines a `MachineFunctionPass` that inspects machine instructions and reports:

- whether the machine function is already marked `Selected`
- how many generic opcodes remain
- compare-like instructions
- simple memory-fold candidates

This is currently an analysis/debugging pass. It is registered, but not added
to the active codegen pipeline.

#### InstructionSchedulingPass.cpp

Defines a `MachineFunctionPass` that scans for:

- compare plus conditional-branch adjacency as a simple macro-fusion signal
- memory operation counts

This file also exports:

```cpp
LLVMInitializeBackendHeuristicsPluginPasses()
```

That registration entry point allows LLVM to discover the plugin's pass
definitions when the shared object is loaded. But registration alone does not
make a pass run; it still has to be inserted into the actual backend pipeline.

## Is It Executed In The Backend Pipeline?

Partially.

- Yes: the plugin is loaded by `llc`, and the `backend-regalloc` option is used
  in the backend register-allocation stage.
- Yes: choosing `-regalloc=backend-regalloc` changes backend behavior because it
  selects LLVM's `basic` allocator.
- No: the custom `BackendHeuristicRegAlloc` `MachineFunctionPass` body is not
  what `llc` is executing for that option today.
- No: `InstructionSelectionPass.cpp` and `InstructionSchedulingPass.cpp` are
  not inserted into the active backend pipeline, so they do not run during the
  normal `run_plugin.sh` or `compare_outputs.sh` flows.

So the short answer is: the plugin participates in backend execution through
the register allocator selection hook, but the custom analysis passes in this
repo are mostly registered scaffolding right now rather than fully wired backend
pipeline stages.

## Practical Interpretation

If you run:

```bash
bash scripts/compare_outputs.sh
```

and see assembly differences, those differences currently come from:

- baseline `llc` using its default allocator
- plugin-loaded `llc` using `-regalloc=backend-regalloc`, which maps to LLVM
  `basic`

They do not currently come from a custom instruction-selection pass, a custom
scheduler, or a custom register-allocation algorithm implemented in this repo.

## Expansion Possibilities

### Register Allocation

This is the most practical place to expand first because the repo already has a
working backend hook through `-regalloc=backend-regalloc`.

Possible directions:

- replace the current alias to `createBasicRegisterAllocator` with a custom
  allocator once you are ready to own allocation decisions
- keep the current selector behavior, but extend the analysis pass to emit
  richer diagnostics about live ranges, spill pressure, copy chains, and
  zeroing idioms
- add heuristics for preferring xor-zeroing patterns, reducing redundant moves,
  or biasing allocation around hot virtual registers
- experiment with spill-cost heuristics on high-pressure blocks in
  `samples/backend_demo.ll`
- compare output quality against multiple allocator choices, not just default vs
  `basic`

### Instruction Selection

This pass is a good place to study how generic machine instructions become
target-specific instructions.

Possible directions:

- log when functions are visited before and after the `Selected` property is set
- count remaining generic opcodes by opcode class to understand where lowering
  is incomplete
- detect simple fold opportunities such as load+op patterns that could become
  target addressing modes
- add target-specific pattern counters for x86 instruction forms you care about
- turn the current debug-only pass into a verifier-style pass that flags missed
  opportunities

### Instruction Scheduling

This pass is a good place to start if you want to reason about pipeline-aware
code shape without fully replacing LLVM's scheduler.

Possible directions:

- expand macro-fusion detection beyond compare+branch adjacency
- track load-to-use spacing, store clustering, and branch density per basic
  block
- detect instruction sequences that are likely to serialize execution or create
  false dependencies
- emit block-level summaries that help explain why one assembly version is
  slower or larger
- evolve the pass from passive inspection into a scheduling advisor or
  transformation once you have a reliable insertion point

## Recommended Next Steps

If your goal is to grow this repo into a real backend experimentation project,
the highest-value sequence is:

1. Make one custom pass actually execute in the active backend pipeline instead
   of only registering it.
2. Keep that first executed pass analysis-only so you can validate placement and
   inspect machine IR safely.
3. Add debug output or counters that clearly prove when the pass runs and on
   which functions.
4. Add one focused heuristic per pass family rather than trying to build a full
   allocator or scheduler immediately.
5. Expand the sample corpus beyond `samples/backend_demo.ll` so you can observe
   behavior on different code shapes.
6. Add repeatable before/after checks using the existing assembly diff and
   runtime scripts.

The best immediate project in this repo is probably:

- wire the instruction-scheduling or instruction-selection pass into a real
  execution point as an analysis pass
- keep register allocation as the visible assembly-diff path for now
- use the executed analysis pass to learn where a later transformation should
  live

## Best Next Learning Steps

The most useful learning path here is to move from observation to controlled
intervention.

Recommended sequence:

1. Learn the Machine IR layer well: `MachineFunction`, `MachineBasicBlock`,
   `MachineInstr`, operands, properties, and debug printing.
2. Study where your chosen pass belongs in codegen: before instruction
   selection, after selection, around register allocation, or near scheduling.
3. Read how LLVM registers backend passes and allocator choices so you can tell
   the difference between "discoverable", "selectable", and "actually run".
4. Practice by writing analysis-only passes first and verifying their output on
   a few hand-picked `.ll` files.
5. Only after that, attempt small transformations such as annotating patterns,
   reordering safe local cases, or changing allocator heuristics in a narrow
   scenario.
6. Keep measuring with assembly diffs, binary size, and rough runtime, but
   treat the current runtime script as directional rather than a precise
   benchmark.

Concrete topics worth learning next:

- LLVM codegen pipeline stages
- `MachineFunctionPass` lifecycle and analysis dependencies
- live intervals, slot indexes, and machine register info
- target-specific instruction properties on x86
- how LLVM's built-in register allocators and schedulers are selected and
  configured

## How To Add A New Pass

Adding a new pass in this repo has two separate parts:

1. define and register the pass
2. make sure there is a real path that causes LLVM to execute it

### Minimal Workflow

1. Create a new source file such as `MyNewPass.cpp`.
2. Implement a `MachineFunctionPass` or another appropriate LLVM pass type.
3. Give it a unique pass ID and pass name.
4. Register it with `INITIALIZE_PASS(...)` or the matching LLVM registration
   pattern.
5. Make sure the plugin entry point initializes it when the shared library is
   loaded.
6. Add the new `.cpp` file to `CMakeLists.txt`.
7. Rebuild with `bash scripts/build_plugin.sh`.
8. Add an execution path for the pass.
9. Verify it runs by printing diagnostics or observing a controlled effect.

### Skeleton

```cpp
#include "llvm/CodeGen/MachineFunctionPass.h"
#include "llvm/InitializePasses.h"
#include "llvm/Pass.h"

using namespace llvm;

namespace llvm {
void initializeMyNewPassPass(PassRegistry &);
}

namespace {

class MyNewPass : public MachineFunctionPass {
public:
  static char ID;

  MyNewPass() : MachineFunctionPass(ID) {
    initializeMyNewPassPass(*PassRegistry::getPassRegistry());
  }

  StringRef getPassName() const override { return "My New Pass"; }

  bool runOnMachineFunction(MachineFunction &MF) override {
    return false;
  }
};

} // namespace

char MyNewPass::ID = 0;

FunctionPass *createMyNewPass() { return new MyNewPass(); }

INITIALIZE_PASS(MyNewPass, "my-new-pass", "My New Pass", false, false)
```

### Add It To The Build

Add the new file to `CMakeLists.txt`:

```cmake
add_library(BackendHeuristicsPlugin MODULE
  RegisterAllocationPass.cpp
  InstructionSelectionPass.cpp
  InstructionSchedulingPass.cpp
  MyNewPass.cpp
)
```

### Register It In The Plugin Entry Point

Call its initializer from the exported plugin hook:

```cpp
extern "C" LLVM_ATTRIBUTE_WEAK void
LLVMInitializeBackendHeuristicsPluginPasses() {
  PassRegistry &Registry = *PassRegistry::getPassRegistry();
  initializeBackendHeuristicRegAllocPass(Registry);
  initializeBackendInstructionSelectionPass(Registry);
  initializeBackendInstructionSchedulingPass(Registry);
  initializeMyNewPassPass(Registry);
}
```

### Important: Registration Is Not Execution

This is the main lesson in the current repo.

If you only:

- create the pass
- register it
- export its initializer

then LLVM can discover it, but it still may never run.

To make it execute, you need one of these:

- a real pipeline insertion point that schedules the pass
- a selector or option path that causes LLVM to instantiate it
- a backend integration point that replaces or augments an existing stage

In this repository today:

- `backend-regalloc` has a real execution path because `llc` recognizes
  `-regalloc=...`
- the instruction-selection and instruction-scheduling passes do not yet have an
  equivalent execution path

### Best Practice For New Passes Here

Start each new pass as analysis-only:

- print the function name
- count one or two machine-level patterns
- return `false`

Once you can prove where it runs and what IR shape it sees, then move on to
small transformations. That will save a lot of time compared with debugging a
transforming pass whose pipeline placement is still uncertain.

## Notes

- LLVM version used locally in this workspace is `20.1.2`.
- The bundled driver assumes the generated assembly exports `backend_demo` with
  the sample's current signature.
- Additional repo notes are in `context.md`.
