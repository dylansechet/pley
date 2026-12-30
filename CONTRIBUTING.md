# Contributing

To report a bug or correct a translation, see
[Contribute to Pley](docs/guide/develop/contributing.md) in the guide.

## Send a change

1. Fork the repository, clone your fork, and
   [run Pley from its source](docs/DEVELOPMENT.md#running-from-source).
2. Make a branch named for the change, such as `fix/server_address_input`.
3. Add what the change needs: tests, a line under `## [Unreleased]` in the
   `CHANGELOG.md` of each app it changes, its documentation, and any new words
   in all ten languages.
4. [Run the checks](AGENTS.md#check-your-work) for the parts you changed.
   GitHub runs them too.
5. Open a pull request with a short title that starts with the area, such as
   `web: Playlists can be renamed`. Say why, what changed and what you tested.
   If people can see the change, add a picture from before and after.

[AGENTS.md](AGENTS.md) has the rules that every change follows: code,
licensing, security and how commits are written.

## The license of a contribution

Pley is under the GNU Affero General Public License, version 3 only, with
an additional permission for app stores ([LICENSE](LICENSE),
[LICENSING.md](LICENSING.md)), and what you contribute is released under it
too. The Kodi add-on (`apps/kodi`) is the exception: contributions to it
come under its own license, the GPL version 2 or later.

Contributions are also made under the Pley
[Contributor License Agreement](CLA.md). Contributors keep the copyright
in their work, which is released under Pley's license; the agreement also
grants Pley's maintainer the right to license contributions under other
terms, such as a commercial license, or with added permissions such as the
one for app stores. That right is the maintainer's alone.

Contributors from before the agreement have agreed to the same terms.

Opening a pull request accepts the agreement, and confirms that you wrote
what it contains, or have the right to contribute it under these terms.
