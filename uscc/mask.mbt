///|
/// Default masking policy for USCC values: keep the first 4 characters and the
/// last 4 characters, e.g. `9144**********136T`.
///
/// ```mbt check
/// test {
///   let options = @uscc.default_mask_options()
///   assert_eq(
///     @mask.mask_middle("91440300708461136T", options),
///     "9144**********136T",
///   )
/// }
/// ```
pub fn default_mask_options() -> @mask.MaskOptions {
  @mask.MaskOptions::new(keep_prefix=4, keep_suffix=4)
}

///|
/// Masks the canonical code of a validated USCC.
///
/// ```mbt check
/// test {
///   let code = @uscc.parse("91440300708461136T")
///   assert_eq(code.mask(), "9144**********136T")
///   assert_eq(
///     code.mask(options=@mask.MaskOptions::new(keep_prefix=2, keep_suffix=6)),
///     "91**********61136T",
///   )
/// }
/// ```
pub fn Uscc::mask(
  self : Uscc,
  options? : @mask.MaskOptions,
) -> String raise @mask.MaskError {
  let opts = match options {
    Some(opts) => opts
    None => default_mask_options()
  }
  @mask.mask_middle(self.code, opts)
}
