#include "llvm/CodeGen/LiveIntervals.h"
#include "llvm/CodeGen/MachineFunctionPass.h"
#include "llvm/CodeGen/MachineInstr.h"
#include "llvm/CodeGen/MachineRegisterInfo.h"
#include "llvm/CodeGen/Passes.h"
#include "llvm/CodeGen/RegAllocRegistry.h"
#include "llvm/CodeGen/SlotIndexes.h"
#include "llvm/CodeGen/TargetInstrInfo.h"
#include "llvm/CodeGen/TargetRegisterInfo.h"
#include "llvm/InitializePasses.h"
#include "llvm/Pass.h"
#include "llvm/Support/raw_ostream.h"

using namespace llvm;

namespace llvm {
void initializeBackendHeuristicRegAllocPass(PassRegistry &);
}

namespace {

class BackendHeuristicRegAlloc : public MachineFunctionPass {
public:
  static char ID;

  BackendHeuristicRegAlloc() : MachineFunctionPass(ID) {
    initializeBackendHeuristicRegAllocPass(*PassRegistry::getPassRegistry());
  }

  StringRef getPassName() const override {
    return "Backend Heuristic Register Allocator";
  }

  void getAnalysisUsage(AnalysisUsage &AU) const override {
    AU.addRequired<LiveIntervalsWrapperPass>();
    AU.addPreserved<LiveIntervalsWrapperPass>();
    AU.addRequired<SlotIndexesWrapperPass>();
    AU.addPreserved<SlotIndexesWrapperPass>();
    MachineFunctionPass::getAnalysisUsage(AU);
  }

  bool runOnMachineFunction(MachineFunction &MF) override {
    MachineRegisterInfo &MRI = MF.getRegInfo();
    const TargetRegisterInfo *TRI = MF.getSubtarget().getRegisterInfo();
    const TargetInstrInfo *TII = MF.getSubtarget().getInstrInfo();
    LiveIntervals &LIS = getAnalysis<LiveIntervalsWrapperPass>().getLIS();

    unsigned ZeroingCandidates = 0;
    for (MachineBasicBlock &MBB : MF) {
      for (MachineInstr &MI : MBB) {
        if (!isZeroingCandidate(MI, *TII))
          continue;

        ++ZeroingCandidates;
        Register DefReg = MI.getOperand(0).getReg();
        dbgs() << "[backend-regalloc] zeroing idiom candidate in "
               << MF.getName() << ": "
               << printReg(DefReg, TRI, 0, &MRI) << '\n';
      }
    }

    dbgs() << "[backend-regalloc] visiting " << MF.getName() << " with "
           << MRI.getNumVirtRegs() << " virtual registers and "
           << ZeroingCandidates << " zeroing-idiom candidates\n";

    (void)LIS;
    return false;
  }

private:
  static bool isZeroingCandidate(const MachineInstr &MI,
                                 const TargetInstrInfo &TII) {
    if (MI.getNumOperands() < 3)
      return false;

    if (!MI.getOperand(0).isReg() || !MI.getOperand(1).isReg() ||
        !MI.getOperand(2).isReg()) {
      return false;
    }

    if (MI.getOperand(1).getReg() != MI.getOperand(2).getReg())
      return false;

    return TII.getName(MI.getOpcode()).contains("XOR");
  }
};

} // namespace

char BackendHeuristicRegAlloc::ID = 0;

FunctionPass *createBackendHeuristicRegAllocPass() {
  return new BackendHeuristicRegAlloc();
}

static RegisterRegAlloc BackendHeuristicRegAllocRegistry(
    "backend-regalloc",
    "Backend register allocator alias to LLVM basic",
    createBasicRegisterAllocator);

INITIALIZE_PASS_BEGIN(BackendHeuristicRegAlloc,
                      "backend-register-allocation",
                      "Backend Heuristic Register Allocator",
                      false,
                      false)
INITIALIZE_PASS_DEPENDENCY(LiveIntervalsWrapperPass)
INITIALIZE_PASS_DEPENDENCY(SlotIndexesWrapperPass)
INITIALIZE_PASS_END(BackendHeuristicRegAlloc,
                    "backend-register-allocation",
                    "Backend Heuristic Register Allocator",
                    false,
                    false)
