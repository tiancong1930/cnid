///|
/// Default masking policy for resident ID numbers: keep the first 3 characters
/// (province-level prefix) and the last 4 characters (birth year + sequence +
/// check digit), e.g. `110***********002X`.
///
/// ```mbt check
/// test {
///   let options = @idcard.default_mask_options()
///   assert_eq(
///     @mask.mask_middle("11010519491231002X", options),
///     "110***********002X",
///   )
/// }
/// ```
pub fn default_mask_options() -> @mask.MaskOptions {
  @mask.MaskOptions::new(keep_prefix=3, keep_suffix=4)
}

///|
/// Masks the canonical number of a validated card.
///
/// ```mbt check
/// test {
///   let today = @civil.CivilDate::{ year: 2026, month: 12, day: 21, }
///   let card = @idcard.parse_at("11010519491231002X", today)
///   assert_eq(card.mask(), "110***********002X")
///   assert_eq(
///     card.mask(options=@mask.MaskOptions::new(keep_prefix=6, keep_suffix=4)),
///     "110105********002X",
///   )
/// }
/// ```
pub fn IdCard::mask(
  self : IdCard,
  options? : @mask.MaskOptions,
) -> String raise @mask.MaskError {
  let opts = match options {
    Some(opts) => opts
    None => default_mask_options()
  }
  @mask.mask_middle(self.number, opts)
}
