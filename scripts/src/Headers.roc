## Pure inspection of the header of a Roc application or package.
Headers := [].{

	## The quoted source declared for the dependency named `shorthand`.
	dependency : Str, Str -> Try(Str, [MissingDependency(Str), DuplicateDependency(Str), InvalidDependency(Str)])
	dependency = |source, shorthand|
		match fields(source).keep_if(|(name, _)| name == shorthand) {
			[(_, value)] =>
				match Str.split_on(value, "\"") {
					[_, declared, ""] => Ok(declared)
					_ => Err(InvalidDependency(shorthand))
				}
			[] => Err(MissingDependency(shorthand))
			_ => Err(DuplicateDependency(shorthand))
		}
}

# Type modules have no header, so only a line that starts an app or package opens one.
fields = |source|
	match Str.split_first(header_onwards(Str.split_on(source, "\n")), "{") {
		Ok({ after, .. }) =>
			match Str.split_first(after, "}") {
				Ok({ before, .. }) => Str.split_on(before, ",").keep_oks(field)
				Err(_) => []
			}
		Err(_) => []
	}

header_onwards = |lines|
	match lines {
		[line, ..] if line.starts_with("app ") or line.starts_with("package ") => Str.join_with(lines, "\n")
		[_, .. as rest] => header_onwards(rest)
		[] => ""
	}

field = |entry|
	match Str.split_first(entry, ":") {
		Ok({ before, after }) => Ok((before.trim(), after.trim()))
		Err(_) => Err(NotAField)
	}

example = "app [main!] {\n\tansi: \"../package/main.roc\",\n\tpf: platform \"https://example.com/cli.tar.zst\",\n}\n\nmain! = |_| { ansi: \"../package/main.roc\" }\n"

expect Headers.dependency(example, "ansi") == Ok("../package/main.roc")
expect Headers.dependency(example, "pf") == Ok("https://example.com/cli.tar.zst")
expect Headers.dependency(example, "weaver") == Err(MissingDependency("weaver"))
expect Headers.dependency("app [main!] { ansi: \"a\", ansi: \"b\" }\n", "ansi") == Err(DuplicateDependency("ansi"))
