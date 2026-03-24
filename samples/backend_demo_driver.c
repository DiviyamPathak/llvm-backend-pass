#include <stdio.h>

extern long long backend_demo(long long, long long, long long, long long,
                              long long, long long, long long, long long);

int main(void) {
  long long result = backend_demo(1, 2, 3, 4, 5, 6, 7, 8);
  printf("%lld\n", result);
  return 0;
}
