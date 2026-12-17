# Development environment and tasks for roc-ansi, realised by roc-blueprint without Nix.
#
#     blueprint run check    # everything the release workflow checks before packaging
#     blueprint run serve    # build the documentation site and preview it
#     blueprint shell        # the environment, to run scripts/*.roc directly
#     blueprint update       # refresh Blueprint.lock
#
# `roc-stable` runs repository scripts; `roc` on PATH tests the package and
# examples on the latest nightly, so nothing here provides a bare `roc`.
# Building, testing and publishing a release is the shared roc-automation
# workflow that .github/workflows/release.yml calls; it runs the `check`,
# `prepare-sbom`, `install-snippet` and `docs-path` tasks here.
# The released SBOM utility is a native executable. Blueprint embeds its
# configuration compiler independently of these environment inputs.
app [config] { pf: platform "https://github.com/lukewilliamboswell/roc-blueprint/releases/download/0.12.0/GSb71LxYHqLohZz8jMfawWEwQcyev9ZdVC26sfsDwfq8.tar.zst" }

import pf.Config
import pf.System

# A final release of the Roc compiler from roc-lang/roc, named by its version,
# as in `0.1.0`. The archive is kept whole: on macOS `roc` links with the
# `darwin` directory beside it.
roc_release : Str -> (System -> Config.Download)
roc_release = |version|
	|system| {
		build = match system {
			"x86_64-linux" => "linux_x86_64"
			"aarch64-linux" => "linux_arm64"
			"aarch64-darwin" => "macos_apple_silicon"
			"x86_64-darwin" => "macos_x86_64"
			_ => return Unavailable
		}
		top = "roc-${build}-${version}"
		Archive("https://github.com/roc-lang/roc/releases/download/${version}/${top}.tar.gz", TarGz, "${top}/roc")
	}

docs_renderer : System -> Config.Download
docs_renderer = |system| match system {
	"x86_64-linux" | "aarch64-linux" | "aarch64-darwin" => File("https://github.com/lukewilliamboswell/roc-automation/releases/download/tools-0.10.1/roc-docs-${system.to_str()}")
	_ => Unavailable
}

sbom_binary : System -> Config.Download
sbom_binary = |system| match system {
	"x86_64-linux" | "aarch64-linux" | "aarch64-darwin" => File("https://github.com/lukewilliamboswell/roc-blueprint/releases/download/0.12.0/blueprint-sbom-${system.to_str()}")
	_ => Unavailable
}

# The utility behind the shared release workflow, from a roc-automation tools release.
release_package : System -> Config.Download
release_package = |system| match system {
	"x86_64-linux" | "aarch64-linux" | "aarch64-darwin" => File("https://github.com/lukewilliamboswell/roc-automation/releases/download/tools-0.10.1/release-package-${system.to_str()}")
	_ => Unavailable
}

config = [
	Name("roc-ansi"),
	Environment(
		"dev",
		[
			Programs([Fetch("roc-stable", roc_release("0.1.0"))]),
			# Every bundle the scripts depend on, including dependencies of
			# dependencies: `roc-stable deps scripts/check_all.roc` lists them.
			RocPackages([
				"https://github.com/roc-lang/basic-cli/releases/download/0.29.0/9WyaGWRAjfxQYBS6Q1BkXR3F1mauDvLUzQDaQmLVAWWC.tar.zst",
				"https://github.com/roc-lang/http/releases/download/1.0.0/6ZUwqYhCS8PU9Mo6MF7oV82ET2o7KYb57CLKDq4cq4sS.tar.zst",
			]),
			# Programs the scripts start.
			Expect(["gh", "git", "gzip", "realpath", "roc", "sh", "shasum", "tar", "unzip"]),
		],
	),
	Environment("docs", [Programs([Fetch("roc-docs", docs_renderer)]), Expect(["realpath", "sh"])]),
	Environment("sbom", [
		Extend("dev"),
		Programs([Fetch("blueprint-sbom", sbom_binary)]),
		Expect(["blueprint", "env", "git", "realpath", "roc", "sh", "shasum", "tar"]),
	]),
	# The shared release workflow runs this utility against the `roc` on PATH; a
	# maintainer runs the same task locally, such as `-- test-examples --update`.
	Environment("release", [Programs([Fetch("release-package", release_package)]), Expect(["roc", "git", "gh", "tar", "unzip", "zip", "chmod", "touch", "env"])]),
	Shell("default", [Use("dev")]),
	# Everything checked before the release workflow packages anything.
	Task("check", [Use("dev"), Run(["scripts/check_all.roc"])]),
	Task("release-package", [Use("release"), Run(["release-package"])]),
	# The reviewed SBOM composition for the bundle the release workflow built.
	Task("prepare-sbom", [Use("dev"), Run(["scripts/prepare_sbom.roc"])]),
	Task("sbom-tool", [Use("sbom"), Run(["blueprint-sbom"])]),
	Task("docs", [Use("docs"), Run(["roc-docs", "build", "--workspace", ".", "--docs-directory", "docs", "--entrypoint", "index.adoc", "--pdf-filename", "roc-ansi.pdf", "--site-url", "https://lukewilliamboswell.github.io/roc-ansi/"])]),
	Task("docs-path", [Use("docs"), Run(["sh", "-c", "realpath \"$(command -v roc-docs)\""])]),
	# The parts of the manual that depend on what is released; see docs/contributing.adoc.
	Task("install-snippet", [Use("dev"), Run(["scripts/write_install_snippet.roc"])]),
	# The API reference of the GitHub Pages site: add it to the rendered manual,
	# or add it and preview the site locally.
	Task("site", [Use("dev"), Run(["scripts/build_site.roc"])]),
	Task("serve", [Use("dev"), Run(["scripts/serve_site.roc"])]),
]
