///|
/// Kind of a supported document number.
#derive(Eq, Debug)
pub(all) enum DocumentKind {
  /// 18-digit resident ID card.
  IdCard18
  /// 15-digit legacy resident ID card (upgraded during parsing).
  IdCard15
  /// 港澳台居民居住证 (Hong Kong).
  ResidencePermitHk
  /// 港澳台居民居住证 (Macau).
  ResidencePermitMacau
  /// 港澳台居民居住证 (Taiwan).
  ResidencePermitTaiwan
  /// Unified Social Credit Code (GB 32100-2015).
  Uscc
  /// Not recognized as any supported, valid document number.
  Unknown
}

///|
/// Machine-readable key for JSON output and logs.
pub fn DocumentKind::key(self : DocumentKind) -> String {
  match self {
    DocumentKind::IdCard18 => "id_card_18"
    DocumentKind::IdCard15 => "id_card_15"
    DocumentKind::ResidencePermitHk => "residence_permit_hk"
    DocumentKind::ResidencePermitMacau => "residence_permit_macau"
    DocumentKind::ResidencePermitTaiwan => "residence_permit_tw"
    DocumentKind::Uscc => "uscc"
    DocumentKind::Unknown => "unknown"
  }
}

///|
/// Chinese label for display.
pub fn DocumentKind::label(self : DocumentKind) -> String {
  match self {
    DocumentKind::IdCard18 => "居民身份证（18 位）"
    DocumentKind::IdCard15 => "旧版居民身份证（15 位）"
    DocumentKind::ResidencePermitHk => "港澳台居民居住证（香港）"
    DocumentKind::ResidencePermitMacau => "港澳台居民居住证（澳门）"
    DocumentKind::ResidencePermitTaiwan =>
      "港澳台居民居住证（台湾）"
    DocumentKind::Uscc => "统一社会信用代码"
    DocumentKind::Unknown => "未知"
  }
}

///|
/// A validated document number produced by `parse_document`.
#derive(Eq, Debug)
pub(all) enum Document {
  IdCard(@idcard.IdCard)
  Uscc(@uscc.Uscc)
}

///|
/// Errors raised by the auto-detecting facade.
#derive(Debug, Eq)
pub(all) suberror CnidError {
  /// The input is neither a valid resident ID / residence permit nor a valid USCC.
  Unrecognized(length~ : Int32)
  /// Custom masking options cannot be applied.
  Mask(@mask.MaskError)
}

///|
/// Human-readable explanation (Chinese) for logs and CLI output.
pub fn CnidError::message(self : CnidError) -> String {
  match self {
    CnidError::Unrecognized(length~) =>
      "无法识别为有效的居民身份证号、港澳台居民居住证号或统一社会信用代码（长度 \{length}）"
    CnidError::Mask(error) => error.message()
  }
}

///|
fn kind_of_idcard(card : @idcard.IdCard) -> DocumentKind {
  match card.kind {
    @idcard.IdCardKind::Resident18 => DocumentKind::IdCard18
    @idcard.IdCardKind::Resident15 => DocumentKind::IdCard15
    @idcard.IdCardKind::ResidencePermit(@idcard.PermitRegion::HongKong) =>
      DocumentKind::ResidencePermitHk
    @idcard.IdCardKind::ResidencePermit(@idcard.PermitRegion::Macau) =>
      DocumentKind::ResidencePermitMacau
    @idcard.IdCardKind::ResidencePermit(@idcard.PermitRegion::Taiwan) =>
      DocumentKind::ResidencePermitTaiwan
  }
}

///|
fn try_idcard_at(
  value : StringView,
  today : @civil.CivilDate,
) -> @idcard.IdCard? {
  let none : @idcard.IdCard? = None
  try @idcard.parse_at(value, today) catch {
    @idcard.IdCardError::_ => none
  } noraise {
    card => Some(card)
  }
}

///|
fn try_uscc(value : StringView) -> @uscc.Uscc? {
  let none : @uscc.Uscc? = None
  try @uscc.parse(value) catch {
    @uscc.UsccError::_ => none
  } noraise {
    code => Some(code)
  }
}

///|
fn resolve_today(today : @civil.CivilDate?) -> @civil.CivilDate {
  match today {
    Some(date) => date
    None => @civil.today_cst()
  }
}

///|
/// Identifies which supported document a **valid** number belongs to, or
/// `Unknown` when it is not valid as any of them.
///
/// Resident ID numbers are tried before USCC codes. Pure variant with an
/// explicit reference date.
///
/// ```mbt check
/// test {
///   let today = @civil.CivilDate::{ year: 2026, month: 12, day: 21, }
///   assert_eq(
///     @cnid.identify_at("11010519491231002X", today),
///     @cnid.DocumentKind::IdCard18,
///   )
///   assert_eq(
///     @cnid.identify_at("110105491231002", today),
///     @cnid.DocumentKind::IdCard15,
///   )
///   assert_eq(
///     @cnid.identify_at("91440300708461136T", today),
///     @cnid.DocumentKind::Uscc,
///   )
///   assert_eq(
///     @cnid.identify_at("91440300708461136A", today),
///     @cnid.DocumentKind::Unknown,
///   )
/// }
/// ```
pub fn identify_at(
  value : StringView,
  today : @civil.CivilDate,
) -> DocumentKind {
  match try_idcard_at(value, today) {
    Some(card) => kind_of_idcard(card)
    None =>
      match try_uscc(value) {
        Some(_) => DocumentKind::Uscc
        None => DocumentKind::Unknown
      }
  }
}

///|
/// Same as `identify_at`, using the current date in UTC+8 when `today` is omitted.
pub fn identify(value : StringView, today? : @civil.CivilDate) -> DocumentKind {
  identify_at(value, resolve_today(today))
}

///|
/// Returns whether `value` is a valid supported document number as of `today`.
pub fn is_valid_at(value : StringView, today : @civil.CivilDate) -> Bool {
  identify_at(value, today) != DocumentKind::Unknown
}

///|
/// Returns whether `value` is a valid supported document number as of today.
///
/// ```mbt check
/// test {
///   let today = @civil.CivilDate::{ year: 2026, month: 12, day: 21, }
///   assert_true(@cnid.is_valid("11010519491231002X", today~))
///   assert_true(@cnid.is_valid("91440300708461136T"))
///   assert_false(@cnid.is_valid("12345"))
/// }
/// ```
pub fn is_valid(value : StringView, today? : @civil.CivilDate) -> Bool {
  identify_at(value, resolve_today(today)) != DocumentKind::Unknown
}

///|
/// Parses any supported document number against an explicit reference date.
///
/// Raises `CnidError::Unrecognized` when the value is not valid as any kind;
/// use `@idcard.parse` or `@uscc.parse` directly to get a field-specific error.
///
/// ```mbt check
/// test {
///   let today = @civil.CivilDate::{ year: 2026, month: 12, day: 21, }
///   match @cnid.parse_document_at("91440300708461136T", today) {
///     @cnid.Document::Uscc(code) => assert_eq(code.department, Some("工商"))
///     _ => fail("expected a Uscc document")
///   }
/// }
/// ```
pub fn parse_document_at(
  value : StringView,
  today : @civil.CivilDate,
) -> Document raise CnidError {
  match try_idcard_at(value, today) {
    Some(card) => Document::IdCard(card)
    None =>
      match try_uscc(value) {
        Some(code) => Document::Uscc(code)
        None => raise CnidError::Unrecognized(length=value.length())
      }
  }
}

///|
/// Same as `parse_document_at`, defaulting `today` to the current date in UTC+8.
pub fn parse_document(
  value : StringView,
  today? : @civil.CivilDate,
) -> Document raise CnidError {
  parse_document_at(value, resolve_today(today))
}

///|
/// Masks any supported, valid document number with the per-kind default policy
/// (resident ID: keep 3 + 4; USCC: keep 4 + 4) or the supplied `options`.
///
/// ```mbt check
/// test {
///   let today = @civil.CivilDate::{ year: 2026, month: 12, day: 21, }
///   inspect(
///     @cnid.mask("11010519491231002X", today~),
///     content="110***********002X",
///   )
///   inspect(@cnid.mask("91440300708461136T"), content="9144**********136T")
///   inspect(
///     @cnid.mask(
///       "91440300708461136T",
///       options=@mask.MaskOptions::new(keep_prefix=2, keep_suffix=6),
///     ),
///     content="91**********61136T",
///   )
/// }
/// ```
pub fn mask(
  value : StringView,
  today? : @civil.CivilDate,
  options? : @mask.MaskOptions,
) -> String raise CnidError {
  let reference = resolve_today(today)
  match try_idcard_at(value, reference) {
    Some(card) => {
      let opts = match options {
        Some(opts) => opts
        None => @idcard.default_mask_options()
      }
      try @mask.mask_middle(card.number, opts) catch {
        @mask.MaskError::_ as error => raise CnidError::Mask(error)
      } noraise {
        masked => masked
      }
    }
    None =>
      match try_uscc(value) {
        Some(code) => {
          let opts = match options {
            Some(opts) => opts
            None => @uscc.default_mask_options()
          }
          try @mask.mask_middle(code.code, opts) catch {
            @mask.MaskError::_ as error => raise CnidError::Mask(error)
          } noraise {
            masked => masked
          }
        }
        None => raise CnidError::Unrecognized(length=value.length())
      }
  }
}
