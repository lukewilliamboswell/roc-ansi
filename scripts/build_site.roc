#!/usr/bin/env roc-stable
app [main!] {
	cli: platform "https://github.com/roc-lang/basic-cli/releases/download/0.29.0/9WyaGWRAjfxQYBS6Q1BkXR3F1mauDvLUzQDaQmLVAWWC.tar.zst",
	roc: "0.1.0",
}

import cli.Path
import src/Script
import src/Site

## Add the API reference to the documentation site.
##
##     scripts/build_site.roc
##     SITE_OUTPUT=.docs-out/pages scripts/build_site.roc
##
## Works on `.docs-out/site`, where the build-docs action renders the manual,
## or on the directory named by `SITE_OUTPUT`, such as the one where the
## documentation workflow restored each release's API reference.
main! = |_args| {
	roc = Script.roc!()?
	output = Path.absolute!(Path.utf8(Script.env_or!("SITE_OUTPUT", ".docs-out/site")?))?
	Site.assemble!(roc, output)
}
