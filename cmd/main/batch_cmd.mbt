///|
async fn read_text_file(path : String) -> String raise CliError {
  let content : String? = try Some(@fs.read_file(path).text()) catch {
    _ => None
  } noraise {
    text => text
  }
  match content {
    Some(text) => text
    None => raise CliError::Io(message="无法读取文件 \{path}")
  }
}

///|
async fn cmd_batch(args : ArrayView[String]) -> Int32 raise CliError {
  if args.length() == 0 || args[0] == "-h" || args[0] == "--help" {
    print_help_batch()
    return 0
  }
  let sub = args[0]
  let rest = args[1:]
  match sub {
    "id" => {
      let parsed = parse_args(
        rest,
        ["--column", "--keep-prefix", "--keep-suffix", "--mask-char"],
        ["--json", "--no-header"],
      )
      if has_switch(parsed, "--help") {
        print_help_batch()
        return 0
      }
      let path = require_positional(parsed, 0, "<file.csv>")
      let column = int_option(parsed, "--column", 1, 1, 1000)
      let has_header = !has_switch(parsed, "--no-header")
      let options = mask_options_from(parsed, 3, 4)
      let text = read_text_file(path)
      let today = @civil.today_cst()
      let rows = try
        @batch.clean_idcards(
          text,
          column,
          has_header~,
          today~,
          mask_options=options,
        )
      catch {
        @mask.MaskError::_ as error => raise CliError::Mask(error)
      } noraise {
        rows => rows
      }
      let output = if has_switch(parsed, "--json") {
        @batch.idcard_batch_to_jsonl(rows)
      } else {
        @batch.idcard_batch_to_csv(rows)
      }
      println(output.trim_end(chars="\n"))
      0
    }
    "uscc" => {
      let parsed = parse_args(
        rest,
        ["--column", "--keep-prefix", "--keep-suffix", "--mask-char"],
        ["--json", "--no-header"],
      )
      if has_switch(parsed, "--help") {
        print_help_batch()
        return 0
      }
      let path = require_positional(parsed, 0, "<file.csv>")
      let column = int_option(parsed, "--column", 1, 1, 1000)
      let has_header = !has_switch(parsed, "--no-header")
      let options = mask_options_from(parsed, 4, 4)
      let text = read_text_file(path)
      let rows = try
        @batch.clean_usccs(text, column, has_header~, mask_options=options)
      catch {
        @mask.MaskError::_ as error => raise CliError::Mask(error)
      } noraise {
        rows => rows
      }
      let output = if has_switch(parsed, "--json") {
        @batch.uscc_batch_to_jsonl(rows)
      } else {
        @batch.uscc_batch_to_csv(rows)
      }
      println(output.trim_end(chars="\n"))
      0
    }
    _ => raise CliError::Usage(message="未知的 batch 子命令 \{sub}")
  }
}
