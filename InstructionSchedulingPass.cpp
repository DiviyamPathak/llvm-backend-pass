#include "llvm/CodeGen/MachineFunctionPass.h"
#include "llvm/CodeGen/MachineInstr.h"
#include "llvm/InitializePasses.h"
#include "llvm/Pass.h"
#include "llvm/Support/Compiler.h"
#include "llvm/Support/raw_ostream.h"

using namespace llvm;

namespace llvm {
void initializeBackendHeuristicRegAllocPass(PassRegistry &);
void initializeBackendInstructionSelectionPass(PassRegistry &);
void initializeBackendInstructionSchedulingPass(PassRegistry &);
}

namespace {

class BackendInstructionScheduling : public MachineFunctionPass {
public:
  static char ID;

  BackendInstructionScheduling() : MachineFunctionPass(ID) {
    initializeBackendInstructionSchedulingPass(
        *PassRegistry::getPassRegistry());
  }

  StringRef getPassName() const override {
    return "Backend Instruction Scheduling Pass";
  }

  bool runOnMachineFunction(MachineFunction &MF) override {
    unsigned MacroFusionPairs = 0;
    unsigned LoadStoreInstrs = 0;

    for (MachineBasicBlock &MBB : MF) {
      MachineInstr *Previous = nullptr;
      for (MachineInstr &MI : MBB) {
        if (MI.isDebugInstr())
          continue;

        if (MI.mayLoadOrStore())
          ++LoadStoreInstrs;

        if (Previous != nullptr && Previous->isCompare() &&
            MI.isConditionalBranch()) {
          ++MacroFusionPairs;
        }

        Previous = &MI;
      }
    }

    dbgs() << "[backend-sched] visiting " << MF.getName()
           << " macro-fusion-pairs=" << MacroFusionPairs
           << " memory-ops=" << LoadStoreInstrs << '\n';

    return false;
  }
};

} // namespace

char BackendInstructionScheduling::ID = 0;

FunctionPass *createBackendInstructionSchedulingPass() {
  return new BackendInstructionScheduling();
}

INITIALIZE_PASS(BackendInstructionScheduling,
                "backend-instruction-scheduling",
                "Backend Instruction Scheduling Pass",
                false,
                false)

extern "C" LLVM_ATTRIBUTE_WEAK void
LLVMInitializeBackendHeuristicsPluginPasses() {
  PassRegistry &Registry = *PassRegistry::getPassRegistry();
  initializeBackendHeuristicRegAllocPass(Registry);
  initializeBackendInstructionSelectionPass(Registry);
  initializeBackendInstructionSchedulingPass(Registry);
}
