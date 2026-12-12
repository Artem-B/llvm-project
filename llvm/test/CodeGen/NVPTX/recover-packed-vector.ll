; RUN: llc -mtriple=nvptx64 -mcpu=sm_80 -mattr=+ptx86 -verify-machineinstrs < %s | FileCheck %s
; RUN: llc -mtriple=nvptx64 -mcpu=sm_100 -mattr=+ptx86 -verify-machineinstrs < %s | FileCheck %s

; Each pair of bytes reconstructs a complete i16 argument.
; CHECK-LABEL: pack_halfwords(
; CHECK-DAG: ld.param::func.b16 [[LO:%rs[0-9]+]], [pack_halfwords_param_0];
; CHECK-DAG: ld.param::func.b16 [[HI:%rs[0-9]+]], [pack_halfwords_param_1];
; CHECK-NOT: prmt
; CHECK: st.shared.v2.b16 {{\[.*\]}}, {[[LO]], [[HI]]};
define void @pack_halfwords(i16 %lo, i16 %hi, ptr addrspace(3) %dst) {
  %lohi = lshr i16 %lo, 8
  %hihi = lshr i16 %hi, 8
  %b0 = trunc i16 %lo to i8
  %b1 = trunc i16 %lohi to i8
  %b2 = trunc i16 %hi to i8
  %b3 = trunc i16 %hihi to i8
  %v0 = insertelement <4 x i8> poison, i8 %b0, i32 0
  %v1 = insertelement <4 x i8> %v0, i8 %b1, i32 1
  %v2 = insertelement <4 x i8> %v1, i8 %b2, i32 2
  %v3 = insertelement <4 x i8> %v2, i8 %b3, i32 3
  store <4 x i8> %v3, ptr addrspace(3) %dst, align 4
  ret void
}

; Shifting the high halfword by seven repeats one bit and loses another.
; CHECK-LABEL: overlapping_bits(
; CHECK: shr.u16 {{.*}}, 7;
; CHECK: st.shared.b32
define void @overlapping_bits(i16 %lo, i16 %hi, ptr addrspace(3) %dst) {
  %lohi = lshr i16 %lo, 8
  %hihi = lshr i16 %hi, 7
  %b0 = trunc i16 %lo to i8
  %b1 = trunc i16 %lohi to i8
  %b2 = trunc i16 %hi to i8
  %b3 = trunc i16 %hihi to i8
  %v0 = insertelement <4 x i8> poison, i8 %b0, i32 0
  %v1 = insertelement <4 x i8> %v0, i8 %b1, i32 1
  %v2 = insertelement <4 x i8> %v1, i8 %b2, i32 2
  %v3 = insertelement <4 x i8> %v2, i8 %b3, i32 3
  store <4 x i8> %v3, ptr addrspace(3) %dst, align 4
  ret void
}

; The last two bytes come from the last halfword of the same load.
; Widening the shuffle to i16 lanes exposes the original packed values.
; CHECK-LABEL: shuffled_copy(
; CHECK: ld.global.v2.b32 {[[LO:%r[0-9]+]], [[HI:%r[0-9]+]]},
; CHECK-NOT: prmt
; CHECK: st.shared.v2.b32 {{\[.*\]}}, {[[LO]], [[HI]]};
define void @shuffled_copy(ptr addrspace(1) %src, ptr addrspace(3) %dst) {
  %v = load <4 x i16>, ptr addrspace(1) %src, align 8
  %bytes = bitcast <4 x i16> %v to <8 x i8>
  %last = extractelement <4 x i16> %v, i32 3
  %pair = bitcast i16 %last to <2 x i8>
  %pad = shufflevector <2 x i8> %pair, <2 x i8> poison, <8 x i32> <i32 0, i32 1, i32 poison, i32 poison, i32 poison, i32 poison, i32 poison, i32 poison>
  %r = shufflevector <8 x i8> %bytes, <8 x i8> %pad, <8 x i32> <i32 0, i32 1, i32 2, i32 3, i32 4, i32 5, i32 8, i32 9>
  store <8 x i8> %r, ptr addrspace(3) %dst, align 8
  ret void
}

; Replacing the last halfword with the first is not an identity.
; CHECK-LABEL: repeat_first(
; CHECK: ld.global.v2.b32
; CHECK: prmt.b32
; CHECK: st.shared.v2.b32
define void @repeat_first(ptr addrspace(1) %src, ptr addrspace(3) %dst) {
  %v = load <4 x i16>, ptr addrspace(1) %src, align 8
  %bytes = bitcast <4 x i16> %v to <8 x i8>
  %last = extractelement <4 x i16> %v, i32 0
  %pair = bitcast i16 %last to <2 x i8>
  %pad = shufflevector <2 x i8> %pair, <2 x i8> poison, <8 x i32> <i32 0, i32 1, i32 poison, i32 poison, i32 poison, i32 poison, i32 poison, i32 poison>
  %r = shufflevector <8 x i8> %bytes, <8 x i8> %pad, <8 x i32> <i32 0, i32 1, i32 2, i32 3, i32 4, i32 5, i32 8, i32 9>
  store <8 x i8> %r, ptr addrspace(3) %dst, align 8
  ret void
}

; NVPTX expands the add into scalar operations. Keep the input bytes available.
; CHECK-LABEL: add_bytes(
; CHECK-NOT: mov.b32
; CHECK: shr.u16
; CHECK: shr.u16
; CHECK: st.b32
define void @add_bytes(i16 %x0, i16 %x1, <4 x i8> %add, ptr %dst) {
  %b0 = trunc i16 %x0 to i8
  %v0 = insertelement <4 x i8> poison, i8 %b0, i32 0
  %s1 = lshr i16 %x0, 8
  %b1 = trunc i16 %s1 to i8
  %v1 = insertelement <4 x i8> %v0, i8 %b1, i32 1
  %b2 = trunc i16 %x1 to i8
  %v2 = insertelement <4 x i8> %v1, i8 %b2, i32 2
  %s3 = lshr i16 %x1, 8
  %b3 = trunc i16 %s3 to i8
  %r = insertelement <4 x i8> %v2, i8 %b3, i32 3
  %sum = add <4 x i8> %r, %add
  store <4 x i8> %sum, ptr %dst, align 4
  ret void
}
