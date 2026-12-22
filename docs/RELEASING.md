# Releasing Audio Lab

Versions follow [Semantic Versioning](https://semver.org/):

| Change | Version |
| --- | --- |
| Saved projects from the new release cannot be opened by the previous one (raise `PROJECT_VERSION` and add a migration) | major |
| New equipment, features or settings | minor |
| Fixes only | patch |

A new `PROJECT_VERSION` must always come with a step in `PROJECT_MIGRATIONS` (`src/app/18-project-storage.js`) and a case in `tests/robustness.browser.cjs`.

## Steps

1. Make sure `main` is green in GitHub Actions, or run `npm test` locally.
2. Move the entries under **Unreleased** in `CHANGELOG.md` into a new section with the version and date, and update the comparison links at the bottom.
3. Set the same version in `package.json` (`npm version <major|minor|patch> --no-git-tag-version`).
4. Commit as `Release vX.Y.Z`, then tag and push:

   ```sh
   git tag -a vX.Y.Z -m "Audio Lab X.Y.Z"
   git push origin main vX.Y.Z
   ```

5. Wait for the CI run on `main`. When every job passes, its **Publish to GitHub Pages** job puts `dist/` online; if any job fails, the previous version stays up. `version.json` on the site records the version and commit being served.
6. Create a GitHub release for the tag and paste the changelog section as its notes.

When the manual `?v=` strings in `index.html` are still used (serving the repository directly), bump the query of every file that changed in the release so browsers fetch the new copy; `dist/` does not need them.

## Publishing

Every push to `main` that passes CI is published, not only tagged releases. The repository setting **Settings → Pages → Build and deployment → Source** must be **GitHub Actions**; with **Deploy from a branch**, GitHub also publishes the raw repository on every push, without waiting for the tests.

- To publish the current `main` again, open **Actions → CI → Run workflow** on `main`.
- To go back to an earlier version, revert the commit on `main` and let CI publish the result.
