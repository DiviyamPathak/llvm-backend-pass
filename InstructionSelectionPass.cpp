#include "llvm/CodeGen/MachineFunction.h"
#include "llvm/CodeGen/MachineFunctionPass.h"
#include "llvm/CodeGen/MachineInstr.h"
#include "llvm/CodeGen/TargetOpcodes.h"
#include "llvm/InitializePasses.h"
#include "llvm/Pass.h"
#include "llvm/Support/raw_ostream.h"

using namespace llvm;

namespace llvm {
void initializeBackendInstructionSelectionPass(PassRegistry &);
}

namespace {

class BackendInstructionSelection : public MachineFunctionPass {
public:
  static char ID;

  BackendInstructionSelection() : MachineFunctionPass(ID) {
    initializeBackendInstructionSelectionPass(*PassRegistry::getPassRegistry());
  }

  StringRef getPassName() const override {
    return "Backend Instruction Selection Pass";
  }

  bool runOnMachineFunction(MachineFunction &MF) override {
    unsigned GenericOpcodes = 0;
    unsigned CompareLikeInstrs = 0;
    unsigned MemoryFoldCandidates = 0;

    for (MachineBasicBlock &MBB : MF) {
      for (MachineInstr &MI : MBB) {
        if (isPreISelGenericOpcode(MI.getOpcode()))
          ++GenericOpcodes;
        if (MI.isCompare())
          ++CompareLikeInstrs;
        if (MI.mayLoad() && MI.getNumDefs() == 1)
          ++MemoryFoldCandidates;
      }
    }

    const bool IsSelected = MF.getProperties().hasProperty(
        MachineFunctionProperties::Property::Selected);

    dbgs() << "[backend-isel] visiting " << MF.getName()
           << " selected=" << (IsSelected ? "yes" : "no")
           << " generic-opcodes=" << GenericOpcodes
           << " compare-like=" << CompareLikeInstrs
           << " fold-candidates=" << MemoryFoldCandidates << '\n';

    return false;
  }
};

} // namespace

char BackendInstructionSelection::ID = 0;

FunctionPass *createBackendInstructionSelectionPass() {
  return new BackendInstructionSelection();
}

INITIALIZE_PASS(BackendInstructionSelection,
                "backend-instruction-selection",
                "Backend Instruction Selection Pass",
                false,
                false)
