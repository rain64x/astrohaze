# Contributing to Astrohaze

Thanks for wanting to help. Bug reports, fixes and features are all welcome.

## Sign your commits (DCO)

Astrohaze uses the [Developer Certificate of Origin](https://developercertificate.org/) instead of a contributor license agreement. By signing off a commit you state that you wrote the change, or otherwise have the right to submit it, under the project's license (AGPL-3.0).

Add the sign-off with the `-s` flag:

```sh
git commit -s -m "fix: correct dasha balance for Ashwini"
```

This adds a line like the one below to the commit message, using the name and email from your git config:

```
Signed-off-by: Your Name <you@example.com>
```

Every commit in a pull request needs this line; CI checks for it. If you forgot:

```sh
git commit --amend -s --no-edit        # the last commit
git rebase --signoff <base-branch>     # every commit on your branch
```

## Commit messages

Use a conventional prefix: `feat:`, `fix:`, `chore:`, `test:`, `docs:` or `style:`. Keep one logical change per commit.

## License of contributions

Contributions are accepted under the [GNU Affero General Public License v3.0](LICENSE), the same license as the project.
