///|
/// Policy for masking the middle of an identifier while keeping its edges.
///
/// Lengths are counted in Unicode scalar values (MoonBit `Char`), not UTF-16
/// code units, so CJK characters count as one position each.
///
/// ```mbt check
/// test {
///   let options = @mask.MaskOptions::new(keep_prefix=3, keep_suffix=4)
///   inspect(
///     @mask.mask_middle("11010519491231002X", options),
///     content="110***********002X",
///   )
/// }
/// ```
#derive(Eq, Debug)
pub(all) struct MaskOptions {
  keep_prefix : Int32
  keep_suffix : Int32
  mask_char : Char
}

///|
/// Creates masking options. Defaults keep one edge character and mask with `*`.
pub fn MaskOptions::new(
  keep_prefix~ : Int32 = 1,
  keep_suffix~ : Int32 = 1,
  mask_char~ : Char = '*',
) -> MaskOptions {
  { keep_prefix, keep_suffix, mask_char, }
}

///|
/// Errors raised when a masking policy cannot be applied to a value.
#derive(Debug, Eq)
pub(all) suberror MaskError {
  /// `keep_prefix` or `keep_suffix` is negative.
  NegativeKeep(keep_prefix~ : Int32, keep_suffix~ : Int32)
  /// The kept edges overlap the whole value (`keep_prefix + keep_suffix > length`).
  MaskRangeTooLarge(length~ : Int32, keep_prefix~ : Int32, keep_suffix~ : Int32)
}

///|
/// Human-readable explanation (Chinese) for logs and CLI output.
pub fn MaskError::message(self : MaskError) -> String {
  match self {
    MaskError::NegativeKeep(keep_prefix~, keep_suffix~) =>
      "保留位数不能为负数（前缀 \{keep_prefix}，后缀 \{keep_suffix}）"
    MaskError::MaskRangeTooLarge(length~, keep_prefix~, keep_suffix~) =>
      "保留位数之和（\{keep_prefix} + \{keep_suffix}）超过原文长度 \{length}"
  }
}

///|
/// Checks that `options` can be applied to a value of `length` characters.
///
/// ```mbt check
/// test {
///   @mask.MaskOptions::new(keep_prefix=2, keep_suffix=2).check(4)
///   @mask.MaskOptions::new().check(2)
/// }
/// ```
pub fn MaskOptions::check(
  self : MaskOptions,
  length : Int32,
) -> Unit raise MaskError {
  if self.keep_prefix < 0 || self.keep_suffix < 0 {
    raise MaskError::NegativeKeep(
      keep_prefix=self.keep_prefix,
      keep_suffix=self.keep_suffix,
    )
  }
  if self.keep_prefix + self.keep_suffix > length {
    raise MaskError::MaskRangeTooLarge(
      length~,
      keep_prefix=self.keep_prefix,
      keep_suffix=self.keep_suffix,
    )
  }
}

///|
/// Replaces the middle characters of `value` with `options.mask_char`.
///
/// The result has the same number of characters as the input.
///
/// ```mbt check
/// test {
///   let options = @mask.MaskOptions::new(keep_prefix=2, keep_suffix=2)
///   inspect(@mask.mask_middle("abcdefghij", options), content="ab******ij")
/// }
/// ```
pub fn mask_middle(
  value : StringView,
  options : MaskOptions,
) -> String raise MaskError {
  let mut length = 0
  for _ in value {
    length += 1
  }
  options.check(length)
  let suffix_from = length - options.keep_suffix
  let buf = StringBuilder()
  let mut index = 0
  for ch in value {
    if index < options.keep_prefix || index >= suffix_from {
      buf.write_char(ch)
    } else {
      buf.write_char(options.mask_char)
    }
    index += 1
  }
  buf.to_string()
}
