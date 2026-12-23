///|
test "default options keep one character at each edge" {
  let options = @mask.MaskOptions::new()
  assert_eq(options, { keep_prefix: 1, keep_suffix: 1, mask_char: '*', })
  assert_eq(@mask.mask_middle("abcdef", options), "a****f")
  assert_eq(@mask.mask_middle("abc", options), "a*c")
  assert_eq(@mask.mask_middle("ab", options), "ab")
}

///|
test "keep prefix and suffix are configurable" {
  let id = "11010519491231002X"
  let keep_3_4 = @mask.MaskOptions::new(keep_prefix=3, keep_suffix=4)
  assert_eq(@mask.mask_middle(id, keep_3_4), "110***********002X")
  let keep_6_4 = @mask.MaskOptions::new(keep_prefix=6, keep_suffix=4)
  assert_eq(@mask.mask_middle(id, keep_6_4), "110105********002X")
  let custom = @mask.MaskOptions::new(
    keep_prefix=2,
    keep_suffix=3,
    mask_char='#',
  )
  assert_eq(
    @mask.mask_middle("91350100M000100Y43", custom),
    "91#############Y43",
  )
}

///|
test "counts Unicode characters rather than UTF-16 code units" {
  let options = @mask.MaskOptions::new(keep_prefix=2, keep_suffix=2)
  // Six characters: 2 kept + 2 masked + 2 kept.
  assert_eq(@mask.mask_middle("张三😀李四王", options), "张三**四王")
  // A surrogate pair counts as one character and stays intact at the edge.
  assert_eq(@mask.mask_middle("😀abc😀", options), "😀a*c😀")
}

///|
test "masking the whole string is allowed" {
  let options = @mask.MaskOptions::new(keep_prefix=0, keep_suffix=0)
  assert_eq(@mask.mask_middle("123456", options), "******")
  assert_eq(@mask.mask_middle("", options), "")
}

///|
test "invalid options are rejected" {
  let id = "11010519491231002X"
  let ok : Bool = try {
    ignore(@mask.mask_middle(id, @mask.MaskOptions::new(keep_prefix=-1)))
    true
  } catch {
    @mask.MaskError::NegativeKeep(keep_prefix~, keep_suffix~) => {
      assert_eq(keep_prefix, -1)
      assert_eq(keep_suffix, 1)
      false
    }
    _ => fail("unexpected error variant")
  } noraise {
    _ => true
  }
  assert_false(ok)
  let ok2 : Bool = try {
    ignore(
      @mask.mask_middle(
        id,
        @mask.MaskOptions::new(keep_prefix=10, keep_suffix=9),
      ),
    )
    true
  } catch {
    @mask.MaskError::MaskRangeTooLarge(length~, keep_prefix~, keep_suffix~) => {
      assert_eq(length, 18)
      assert_eq(keep_prefix, 10)
      assert_eq(keep_suffix, 9)
      false
    }
    _ => fail("unexpected error variant")
  } noraise {
    _ => true
  }
  assert_false(ok2)
}

///|
test "error messages mention the offending numbers" {
  let e = @mask.MaskError::MaskRangeTooLarge(
    length=4,
    keep_prefix=3,
    keep_suffix=2,
  )
  assert_true(e.message().contains("4"))
  let n = @mask.MaskError::NegativeKeep(keep_prefix=-1, keep_suffix=2)
  assert_true(n.message().contains("-1"))
}
