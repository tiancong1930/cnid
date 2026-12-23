///|
async fn dispatch(args : ArrayView[String]) -> Int32 raise CliError {
  if args.length() == 0 {
    print_help_global()
    return 0
  }
  let command = args[0]
  let rest = args[1:]
  match command {
    "-h" | "--help" | "help" => {
      print_help_global()
      0
    }
    "-V" | "--version" | "version" => {
      println(version_string())
      0
    }
    "id" => cmd_id(rest)
    "uscc" => cmd_uscc(rest)
    "region" => cmd_region(rest)
    "batch" => cmd_batch(rest)
    "identify" => cmd_identify(rest)
    _ => raise CliError::Usage(message="未知命令 \{command}")
  }
}

///|
fn has_json_flag(args : ArrayView[String]) -> Bool {
  for arg in args {
    if arg == "--json" {
      return true
    }
  }
  false
}

///|
fn main {
  let args = @env.args()
  let rest = if args.length() > 1 { args[1:] } else { args[0:0] }
  let json_mode = has_json_flag(rest)
  let code : Int32 = try dispatch(rest) catch {
    CliError::_ as error => {
      let message = cli_error_message(error)
      let exit_code = match error {
        CliError::Usage(_) => 2
        _ => 1
      }
      if json_mode {
        let payload = @batch.json_string(message)
        println("{\n  \"ok\": false,\n  \"error\": \{payload}\n}")
      } else {
        eprintln("错误: \{message}")
        if exit_code == 2 {
          eprintln("运行 `cnid --help` 查看用法。")
        }
      }
      exit_code
    }
  } noraise {
    code => code
  }
  @env.exit(code)
}
