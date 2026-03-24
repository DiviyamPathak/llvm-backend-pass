define i64 @backend_demo(i64 %a, i64 %b, i64 %c, i64 %d,
                         i64 %e, i64 %f, i64 %g, i64 %h) {
entry:
  %t0 = add i64 %a, %b
  %t1 = add i64 %c, %d
  %t2 = add i64 %e, %f
  %t3 = add i64 %g, %h
  %t4 = mul i64 %t0, 3
  %t5 = mul i64 %t1, 5
  %t6 = mul i64 %t2, 7
  %t7 = mul i64 %t3, 11
  %t8 = xor i64 %t4, %t6
  %t9 = xor i64 %t5, %t7
  %t10 = add i64 %t8, %t9
  %t11 = sub i64 %t4, %t5
  %t12 = add i64 %t6, %t7
  %t13 = xor i64 %t11, %t12
  %t14 = add i64 %t10, %t13
  %t15 = add i64 %t0, %t1
  %t16 = add i64 %t2, %t3
  %t17 = mul i64 %t15, %t16
  %t18 = add i64 %t17, %t14
  ret i64 %t18
}
