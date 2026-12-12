; RUN: llc -mtriple=aarch64-linux-gnu -global-isel=0 -verify-machineinstrs < %s | FileCheck %s

; A legal vector add can use the two original words without byte extracts.
; CHECK-LABEL: add_bytes:
; CHECK: fmov s[[V:[0-9]+]], w0
; CHECK-NEXT: mov v[[V]].s[1], w1
; CHECK-NEXT: add v0.8b, v[[V]].8b, v0.8b
; CHECK-NEXT: str d0, [x2]
define void @add_bytes(i32 %x0, i32 %x1, <8 x i8> %add, ptr %dst) {
  %b0 = trunc i32 %x0 to i8
  %v0 = insertelement <8 x i8> poison, i8 %b0, i32 0
  %s1 = lshr i32 %x0, 8
  %b1 = trunc i32 %s1 to i8
  %v1 = insertelement <8 x i8> %v0, i8 %b1, i32 1
  %s2 = lshr i32 %x0, 16
  %b2 = trunc i32 %s2 to i8
  %v2 = insertelement <8 x i8> %v1, i8 %b2, i32 2
  %s3 = lshr i32 %x0, 24
  %b3 = trunc i32 %s3 to i8
  %v3 = insertelement <8 x i8> %v2, i8 %b3, i32 3
  %b4 = trunc i32 %x1 to i8
  %v4 = insertelement <8 x i8> %v3, i8 %b4, i32 4
  %s5 = lshr i32 %x1, 8
  %b5 = trunc i32 %s5 to i8
  %v5 = insertelement <8 x i8> %v4, i8 %b5, i32 5
  %s6 = lshr i32 %x1, 16
  %b6 = trunc i32 %s6 to i8
  %v6 = insertelement <8 x i8> %v5, i8 %b6, i32 6
  %s7 = lshr i32 %x1, 24
  %b7 = trunc i32 %s7 to i8
  %r = insertelement <8 x i8> %v6, i8 %b7, i32 7
  %sum = add <8 x i8> %r, %add
  store <8 x i8> %sum, ptr %dst, align 8
  ret void
}
