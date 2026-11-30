; tess_quad_vs, a post-tessellation vertex function (Metal's quad patch of four control points): the LLVM IR a Metal
; compiler would emit for
;
;     struct CP { float2 pos [[attribute(0)]]; };
;     struct Vary { float4 position [[position]]; float4 color; };
;     [[patch(quad, 4)]] vertex Vary tess_quad_vs(patch_control_point<CP> cp [[stage_in]], float2 uv [[position_in_patch]])
;     {
;       float2 p = mix(mix(cp[0].pos, cp[1].pos, uv.x), mix(cp[3].pos, cp[2].pos, uv.x), uv.y);
;       return { float4(p, 0, 1), float4(uv.x, uv.y, 0, 1) };     // red along u, green along v
;     }
;
; Hand-written, ours, MIT. The shape is Apple's convention as ARKitUI's tessellation_vertex_quad spells it: the
; control points read through NAME.MTL_CONTROL_POINT_FN(point, handle), the entry's fourth node naming the patch.
; Its varying links to tri_color_fs by name ("generated(5colorDv4_f)").
;
;   llvm-as tess_quad_vs.ll -o tess_quad_vs.bc

source_filename = "tess_quad_vs"
target datalayout = "e-p:64:64:64-i1:8:8-i8:8:8-i16:16:16-i32:32:32-i64:64:64-f32:32:32-f64:64:64-v16:16:16-v24:32:32-v32:32:32-v48:64:64-v64:64:64-v96:128:128-v128:128:128-v192:256:256-v256:256:256-v512:512:512-v1024:1024:1024-n8:16:32"
target triple = "air64-apple-ios16.5.0"

%struct._patch_control_point_t = type opaque

define <{ <4 x float>, <4 x float> }> @tess_quad_vs(ptr %cp, <2 x float> %uv) local_unnamed_addr {
  %u = extractelement <2 x float> %uv, i64 0
  %v = extractelement <2 x float> %uv, i64 1
  %c0 = tail call { <2 x float> } @_Z2CP.MTL_CONTROL_POINT_FN(i32 0, ptr %cp)
  %c1 = tail call { <2 x float> } @_Z2CP.MTL_CONTROL_POINT_FN(i32 1, ptr %cp)
  %c2 = tail call { <2 x float> } @_Z2CP.MTL_CONTROL_POINT_FN(i32 2, ptr %cp)
  %c3 = tail call { <2 x float> } @_Z2CP.MTL_CONTROL_POINT_FN(i32 3, ptr %cp)
  %p0 = extractvalue { <2 x float> } %c0, 0
  %p1 = extractvalue { <2 x float> } %c1, 0
  %p2 = extractvalue { <2 x float> } %c2, 0
  %p3 = extractvalue { <2 x float> } %c3, 0
  %us = insertelement <2 x float> undef, float %u, i64 0
  %uu = shufflevector <2 x float> %us, <2 x float> undef, <2 x i32> zeroinitializer
  %vs = insertelement <2 x float> undef, float %v, i64 0
  %vv = shufflevector <2 x float> %vs, <2 x float> undef, <2 x i32> zeroinitializer
  ; bottom = p0 + (p1 - p0) u, top = p3 + (p2 - p3) u, p = bottom + (top - bottom) v
  %d01 = fsub <2 x float> %p1, %p0
  %m01 = fmul <2 x float> %d01, %uu
  %bot = fadd <2 x float> %p0, %m01
  %d32 = fsub <2 x float> %p2, %p3
  %m32 = fmul <2 x float> %d32, %uu
  %top = fadd <2 x float> %p3, %m32
  %dtb = fsub <2 x float> %top, %bot
  %mtb = fmul <2 x float> %dtb, %vv
  %p = fadd <2 x float> %bot, %mtb
  %px = extractelement <2 x float> %p, i64 0
  %py = extractelement <2 x float> %p, i64 1
  %pos0 = insertelement <4 x float> <float 0.000000e+00, float 0.000000e+00, float 0.000000e+00, float 1.000000e+00>, float %px, i64 0
  %pos = insertelement <4 x float> %pos0, float %py, i64 1
  %col0 = insertelement <4 x float> <float 0.000000e+00, float 0.000000e+00, float 0.000000e+00, float 1.000000e+00>, float %u, i64 0
  %col = insertelement <4 x float> %col0, float %v, i64 1
  %r0 = insertvalue <{ <4 x float>, <4 x float> }> undef, <4 x float> %pos, 0
  %r1 = insertvalue <{ <4 x float>, <4 x float> }> %r0, <4 x float> %col, 1
  ret <{ <4 x float>, <4 x float> }> %r1
}

declare { <2 x float> } @_Z2CP.MTL_CONTROL_POINT_FN(i32, ptr) local_unnamed_addr

!air.vertex = !{!0}
!air.version = !{!9}
!air.language_version = !{!10}

!0 = !{ptr @tess_quad_vs, !1, !4, !8}
!1 = !{!2, !3}
!2 = !{!"air.position", !"air.arg_type_name", !"float4", !"air.arg_name", !"position"}
!3 = !{!"air.vertex_output", !"generated(5colorDv4_f)", !"air.arg_type_name", !"float4", !"air.arg_name", !"color"}
!4 = !{!5, !7}
!5 = !{i32 0, !"air.patch_control_point_input", !6, !11}
!6 = !{!"air.patch_control_point_function", ptr @_Z2CP.MTL_CONTROL_POINT_FN}
!11 = !{!"air.location_index", i32 0, i32 1, !"air.arg_type_name", !"float2", !"air.arg_name", !"pos"}
!7 = !{i32 1, !"air.position_in_patch", !"air.arg_type_name", !"float2", !"air.arg_name", !"uv"}
!8 = !{!"air.patch", !"quad", !"air.patch_control_point", i32 4}
!9 = !{i32 2, i32 8, i32 0}
!10 = !{!"Metal", i32 3, i32 2, i32 0}
