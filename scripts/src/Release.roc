import Text

## Names and URLs of what a roc-ansi release publishes.
Release := [].{

	## The repository that publishes releases, in owner/name form.
	repository : Str
	repository = "lukewilliamboswell/roc-ansi"

	## The package name used in asset names.
	name : Str
	name = "roc-ansi"

	## The shorthand applications give the package in their header.
	shorthand : Str
	shorthand = "ansi"

	## Whether `value` is a release version: `x.y.z`, optionally with a
	## `-prerelease` suffix.
	valid_version : Str -> Bool
	valid_version = |value|
		match Str.split_first(value, "-") {
			Ok({ before, after }) => core_version(before) and Text.is_plain(after, ".-")
			Err(_) => core_version(value)
		}

	## GitHub release page for the compiler recorded in the source SBOM.
	compiler_url : Str -> Try(Str, [InvalidCompiler])
	compiler_url = |version|
		if Release.valid_version(version) {
			Ok("https://github.com/roc-lang/roc/releases/tag/${version}")
		} else if version.starts_with("nightly-") and Text.is_plain(version.drop_prefix("nightly-"), "-._") {
			Ok("https://github.com/roc-lang/nightlies/releases/tag/${version}")
		} else {
			Err(InvalidCompiler)
		}

	## Whether `value` is a version that has API documentation: exactly `x.y.z`.
	valid_docs_version : Str -> Bool
	valid_docs_version = |value| core_version(value)

	## Whether `value` is the file name `roc bundle` gives a package archive.
	valid_bundle_file : Str -> Bool
	valid_bundle_file = |value| value.ends_with(".tar.zst") and Text.is_alphanumeric(value.drop_suffix(".tar.zst"))

	## The immutable URL of a bundle attached to the release `version`.
	bundle_url : Str, Str -> Try(Str, [InvalidVersion(Str), InvalidBundleFile(Str)])
	bundle_url = |version, bundle_file|
		if !Release.valid_version(version) {
			Err(InvalidVersion(version))
		} else if !Release.valid_bundle_file(bundle_file) {
			Err(InvalidBundleFile(bundle_file))
		} else {
			Ok("https://github.com/${Release.repository}/releases/download/${version}/${bundle_file}")
		}

	## The examples archive attached to the release `version`, as the shared
	## release workflow names it.
	examples_archive : Str -> Str
	examples_archive = |version| "${Release.name}-examples-${version}.zip"

	## Pick the examples archive out of the asset names of the release `version`.
	find_examples_archive : Str, List(Str) -> [Zip(Str), Missing]
	find_examples_archive = |version, assets|
		if (assets.contains(Release.examples_archive(version))) Zip(Release.examples_archive(version)) else Missing

	## The documentation archive attached to the release `version`.
	docs_archive : Str -> Str
	docs_archive = |version| "${Release.name}-docs-${version}.zip"

	## The plan `actions/restore-release-docs` follows to assemble the site:
	## the manual that build-docs renders into `.docs-out/site`, with the
	## documentation archive of each of `versions` mounted under its version,
	## published into a fresh `.docs-out/pages`. JSON, with paths relative to
	## the repository root, where the plan is written.
	restore_plan : List(Str) -> Str
	restore_plan = |versions| {
		mounts = Release.newest_first(versions).map(
			|version|
				"{\"mount\":\"${version}\",\"archive_root\":\"${version}\",\"source\":{\"type\":\"release\",\"repository\":\"${Release.repository}\",\"tag\":\"${version}\",\"asset_name\":\"${Release.docs_archive(version)}\"}}",
		)
		"{\"schema_version\":1,\"destination\":\".docs-out/pages\",\"working_tree_mounts\":[{\"mount\":\".\",\"source_dir\":\".docs-out/site\"}],\"mounts\":[${Str.join_with(mounts, ",")}]}\n"
	}

	## The address the documentation site is served from.
	site : Str
	site = "https://lukewilliamboswell.github.io/roc-ansi"

	## The part of the manual that names one release: a first program whose
	## header holds that release's bundle `url`, and links to its API
	## reference, examples and notes. It is AsciiDoc, generated because a
	## bundle URL holds a hash that cannot be written by hand.
	install_snippet : Str, Str, Str -> Str
	install_snippet = |version, url, examples_asset| {
		release = "https://github.com/${Release.repository}/releases"
		Str.join_with(
			[
				".The latest release is ${version}",
				"[source,roc]",
				"----",
				"app [main!] {",
				"\tansi: \"${url}\",",
				"}",
				"",
				"import ansi.ANSI",
				"",
				"main! = |_args| {",
				"\techo!(ANSI.color(\"hello\", { fg: Standard(Green), bg: Default }))",
				"\tOk({})",
				"}",
				"----",
				"",
				"For release ${version}:",
				"",
				"* ${Release.site}/${version}/[API reference]",
				"* ${release}/download/${version}/${examples_asset}[Examples], each depending on this release",
				"* ${release}/tag/${version}[Release notes]",
				"",
			],
			"\n",
		)
	}

	## Order `x.y.z` versions from newest to oldest, comparing numbers, not text.
	newest_first : List(Str) -> List(Str)
	newest_first = |versions|
		List.sort_with(versions.map(|version| (numbers(version), version)), |(left, _), (right, _)| compare_numbers(right, left))
			.map(|(_, version)| version)

	## The part of the manual that links the API reference of every version
	## on the site: `main`, then each of `versions`, newest first. AsciiDoc.
	api_versions : List(Str) -> Str
	api_versions = |versions|
		Str.join_with(
			["* ${Release.site}/main/[main], which is not released yet"]
				.concat(Release.newest_first(versions).map(|version| "* ${Release.site}/${version}/[${version}]"))
				.append(""),
			"\n",
		)
}

numbers = |version| Str.split_on(version, ".").map(|part| U64.from_str(part).ok_or(0))

compare_numbers = |left, right|
	match (left, right) {
		([a, .. as left_rest], [b, .. as right_rest]) =>
			if (a < b) Before else if (a > b) After else compare_numbers(left_rest, right_rest)
		([], []) => Same
		([], _) => Before
		(_, []) => After
	}

core_version = |value|
	match Str.split_on(value, ".") {
		[major, minor, patch] => Text.is_digits(major) and Text.is_digits(minor) and Text.is_digits(patch)
		_ => Bool.False
	}

sample_url = "https://github.com/lukewilliamboswell/roc-ansi/releases/download/0.14.0/Abc123.tar.zst"

expect Release.valid_version("0.14.0") and Release.valid_version("1.0.0-rc.1")
expect !Release.valid_version("0.14") and !Release.valid_version("v0.14.0") and !Release.valid_version("0.14.0-") and !Release.valid_version("0.14.0/x") and !Release.valid_version("latest")
expect Release.valid_docs_version("0.14.0") and !Release.valid_docs_version("1.0.0-rc.1")
expect Release.valid_bundle_file("Abc123.tar.zst") and !Release.valid_bundle_file("../Abc123.tar.zst") and !Release.valid_bundle_file(".tar.zst") and !Release.valid_bundle_file("Abc123.tar.gz")
expect Release.bundle_url("0.14.0", "Abc123.tar.zst") == Ok(sample_url)
expect Release.bundle_url("latest", "Abc123.tar.zst") == Err(InvalidVersion("latest"))
expect Release.bundle_url("0.14.0", "a/b.tar.zst") == Err(InvalidBundleFile("a/b.tar.zst"))
expect Release.examples_archive("0.14.0") == "roc-ansi-examples-0.14.0.zip"
expect Release.find_examples_archive("0.14.0", ["Abc123.tar.zst", "roc-ansi-docs-0.14.0.zip", "roc-ansi-examples-0.14.0.zip"]) == Zip("roc-ansi-examples-0.14.0.zip")
expect Release.find_examples_archive("0.13.1", ["roc-ansi-examples-0.13.1.tar.gz"]) == Missing
expect Release.find_examples_archive("0.14.0", ["roc-ansi-examples-0.13.1.zip"]) == Missing
expect Release.docs_archive("0.14.0") == "roc-ansi-docs-0.14.0.zip"
expect Release.install_snippet("0.14.0", sample_url, "roc-ansi-examples-0.14.0.zip").contains("\tansi: \"${sample_url}\",\n")
expect Release.install_snippet("0.14.0", sample_url, "roc-ansi-examples-0.14.0.zip").contains("* https://lukewilliamboswell.github.io/roc-ansi/0.14.0/[API reference]\n* https://github.com/lukewilliamboswell/roc-ansi/releases/download/0.14.0/roc-ansi-examples-0.14.0.zip[Examples]")
expect Release.restore_plan([]) == "{\"schema_version\":1,\"destination\":\".docs-out/pages\",\"working_tree_mounts\":[{\"mount\":\".\",\"source_dir\":\".docs-out/site\"}],\"mounts\":[]}\n"
expect Release.restore_plan(["0.13.2", "0.14.0"]).contains("[{\"mount\":\"0.14.0\",\"archive_root\":\"0.14.0\",\"source\":{\"type\":\"release\",\"repository\":\"lukewilliamboswell/roc-ansi\",\"tag\":\"0.14.0\",\"asset_name\":\"roc-ansi-docs-0.14.0.zip\"}},{\"mount\":\"0.13.2\",")
expect Release.newest_first(["0.9.0", "0.13.1", "0.10.0", "0.13.0"]) == ["0.13.1", "0.13.0", "0.10.0", "0.9.0"]
expect Release.api_versions(["0.9.0", "0.10.0"]) == "* https://lukewilliamboswell.github.io/roc-ansi/main/[main], which is not released yet\n* https://lukewilliamboswell.github.io/roc-ansi/0.10.0/[0.10.0]\n* https://lukewilliamboswell.github.io/roc-ansi/0.9.0/[0.9.0]\n"

expect Release.compiler_url("0.1.0") == Ok("https://github.com/roc-lang/roc/releases/tag/0.1.0")
expect Release.compiler_url("nightly-2026-12-09-43f9ac8") == Ok("https://github.com/roc-lang/nightlies/releases/tag/nightly-2026-12-09-43f9ac8")
expect Release.compiler_url("dev") == Err(InvalidCompiler)
expect Release.compiler_url("nightly-") == Err(InvalidCompiler)
expect Release.compiler_url("nightly-../foo") == Err(InvalidCompiler)
