	.file	"test.ll"
	.text
	.globl	my_function                     # -- Begin function my_function
	.p2align	4
	.type	my_function,@function
my_function:                            # @my_function
	.cfi_startproc
# %bb.0:                                # %entry
                                        # kill: def $edi killed $edi def $rdi
	addl	%esi, %edi
	leal	-10(%rdi,%rdi), %eax
	retq
.Lfunc_end0:
	.size	my_function, .Lfunc_end0-my_function
	.cfi_endproc
                                        # -- End function
	.section	".note.GNU-stack","",@progbits
