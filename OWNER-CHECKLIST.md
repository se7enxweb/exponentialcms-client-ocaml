# Owner checklist: opam-repository for exponentialcms-client

The release workflow (`.github/workflows/release.yml`) turns every tag `v<version>` into a GitHub release with the
source tarball `exponentialcms-client-<version>.tar.gz`, `SHA256SUMS` and `exponentialcms-client.<version>.opam`: the
opam file for [ocaml/opam-repository](https://github.com/ocaml/opam-repository), with the tarball's URL and its sha256
and sha512 checksums, checked by `opam lint`. opam-repository has no tokens and no trusted publishing: a package gets
in through a pull request that its maintainers review and merge. The package name `exponentialcms-client` was free on
opam on 2026-12-16.

**State (2026-12-16): waiting for the owner.** 0.0.1 is a GitHub release; the opam-repository pull request is not
opened yet.

## 1. The pull request (one version at a time)

With the GitHub account that is to appear as the submitter (the `maintainer` in the opam file is
`7x <info@se7enx.com>`):

```sh
gh repo fork ocaml/opam-repository --clone=true --remote=true -- --depth=1   # once; later: git pull upstream master
cd opam-repository
git checkout -b exponentialcms-client.0.0.1
mkdir -p packages/exponentialcms-client/exponentialcms-client.0.0.1
gh release download v0.0.1 -R se7enxweb/exponentialcms-client-ocaml -p 'exponentialcms-client.0.0.1.opam' \
  -O packages/exponentialcms-client/exponentialcms-client.0.0.1/opam
git add packages/exponentialcms-client
git commit -m "[new release] exponentialcms-client (0.0.1)"
git push -u origin exponentialcms-client.0.0.1
gh pr create -R ocaml/opam-repository --base master \
  --title "[new release] exponentialcms-client (0.0.1)" \
  --body "The OCaml client of the Exponential CMS content REST API, generated from its OpenAPI 3.1 contract. https://github.com/se7enxweb/exponentialcms-client-ocaml"
```

Or with [opam-publish](https://github.com/ocaml-opam/opam-publish), which does the same from the release tarball and
asks for a GitHub token once: `opam install opam-publish`, then, in a checkout of the tag `v0.0.1`,
`opam publish https://github.com/se7enxweb/exponentialcms-client-ocaml/releases/download/v0.0.1/exponentialcms-client-0.0.1.tar.gz`.

## 2. The review

The opam-repository CI builds the package on many OCaml versions and platforms and checks the lower bounds of the
dependencies. When it asks for a change (a bound, a field), the fix goes into `dune-project` here, and comes out as the
next version (0.0.2): a released tarball and its checksums are never changed. A change only to the opam file of the
pull request (a dependency bound) can be made in the pull request itself, as the reviewers suggest.

After the merge the package is on <https://ocaml.org/p/exponentialcms-client> with its documentation, and
`opam install exponentialcms-client` works after `opam update`.

## Afterwards

Every later version: the same pull request with the `.opam` file of its release, in
`packages/exponentialcms-client/exponentialcms-client.<version>/opam`.
