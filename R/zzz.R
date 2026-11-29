.onLoad <- function(libname, pkgname) {
  # S7 copies a parent class into its subclasses when the package is
  # installed, so rebuild the vecvec subclasses from the installed vecvec.
  ns <- topenv()
  assign(
    "class_stylish",
    S7::new_class("stylish", parent = vecvec::class_vecvec, package = "mixcel"),
    envir = ns
  )
  assign(
    "class_mixcel",
    S7::new_class("mixcel", parent = vecvec::class_vecvec, package = "mixcel"),
    envir = ns
  )

  vecvec::vecvec_register(
    class_stylish,
    f_ptype2 = vec_ptype2_stylish,
    f_cast_to = vec_cast_to_stylish
  )
  vecvec::vecvec_register(
    class_mixcel,
    f_ptype2 = vec_ptype2_mixcel,
    f_cast_to = vec_cast_to_mixcel
  )

  invisible()
}
