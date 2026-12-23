///|
/// Small deterministic xorshift64* generator used for synthetic test data.
///
/// Synthetic IDs are not secrets; when `--seed` is omitted the CLI mixes the
/// system clock into the seed so repeated invocations produce different data.
struct Rng {
  mut state : UInt64
}

///|
fn Rng::new(seed : UInt64) -> Rng {
  let mixed = if seed == 0UL {
    0x9E3779B97F4A7C15UL
  } else {
    seed ^ ((seed >> 30) * 0xBF58476D1CE4E5B9UL)
  }
  { state: if mixed == 0UL { 1UL } else { mixed }, }
}

///|
fn Rng::next(self : Rng) -> UInt64 {
  let mut x = self.state
  x = x ^ (x >> 12)
  x = x ^ (x << 25)
  x = x ^ (x >> 27)
  self.state = x
  x * 0x2545F4914F6CDD1DUL
}

///|
fn default_seed() -> UInt64 {
  let now = @env.now()
  let mixed = now ^ (now << 13) ^ (now >> 7) ^ 0x9E3779B97F4A7C15UL
  if mixed == 0UL {
    1UL
  } else {
    mixed
  }
}
