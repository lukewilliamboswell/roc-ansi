#!/usr/bin/env roc-stable
app [main!] {
	cli: platform "https://github.com/roc-lang/basic-cli/releases/download/0.29.0/9WyaGWRAjfxQYBS6Q1BkXR3F1mauDvLUzQDaQmLVAWWC.tar.zst",
	roc: "0.1.0",
}

import cli.Path
import src/Published
import src/Release
import src/Script

## Write the parts of the manual that depend on what has been released: a
## first program holding the latest release's bundle URL, with links to its
## API reference, examples and notes; and the list of every version's API
## reference. Also writes the plan the documentation workflow gives
## `actions/restore-release-docs` to mount each published version's API
## reference beside the manual.
##
##     scripts/write_install_snippet.roc
##     RELEASE_VERSION=0.14.0 BUNDLE_URL=https://... scripts/write_install_snippet.roc
##
## Writes `docs/generated/latest-release.adoc` and `api-versions.adoc`, which
## the manual includes and Git ignores, and `.release-docs.json`, which Git
## ignores too. Rendering the manual clears `.docs-out`, so the plan is kept
## outside it. Needs `gh` to be authenticated. With
## `RELEASE_VERSION` and `BUNDLE_URL` the latest release is taken to be that
## one: the release workflow does this so a release's manual names the release
## it is publishing.
main! = |_args| {
	generated : Path
	generated = "docs/generated"
	documented = Published.documented!()?
	(snippet, versions) = match Script.env_or!("RELEASE_VERSION", "")? {
		"" => {
			latest = Published.release!("")?
			bundle_file = match latest.assets.keep_if(Release.valid_bundle_file) {
				[only] => only
				_ => return Script.fail!("release ${latest.tag} does not have exactly one bundle attached")
			}
			examples = match Release.find_examples_archive(latest.tag, latest.assets) {
				Zip(name) => name
				Missing => return Script.fail!("release ${latest.tag} has no examples archive attached")
			}
			(Release.install_snippet(latest.tag, bundle_url!(latest.tag, bundle_file)?, examples), documented)
		}
		version => {
			# The release workflow names the bundle it built and will publish.
			url = Script.env!("BUNDLE_URL")?
			# A prerelease publishes no API reference of its own.
			listed = if (Release.valid_docs_version(version) and !documented.contains(version)) documented.append(version) else documented
			(Release.install_snippet(version, url, Release.examples_archive(version)), listed)
		}
	}
	Path.create_all!(generated)?
	Path.write_utf8!(Path.join(generated, "latest-release.adoc"), snippet)?
	Path.write_utf8!(Path.join(generated, "api-versions.adoc"), Release.api_versions(versions))?
	# Only published archives can be restored, so the plan leaves out a release
	# that the release workflow is still publishing.
	Path.write_utf8!(".release-docs.json", Release.restore_plan(documented))?
	Script.info!("GENERATED", Path.display(generated))
}

bundle_url! = |version, bundle_file|
	match Release.bundle_url(version, bundle_file) {
		Ok(url) => Ok(url)
		Err(_) => Script.fail!("${version} and ${bundle_file} do not name a release bundle")
	}
