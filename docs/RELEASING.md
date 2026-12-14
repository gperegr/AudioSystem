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

5. Run `npm run build` and publish the contents of `dist/`. `dist/version.json` records the version and commit that were built.
6. Create a GitHub release for the tag and paste the changelog section as its notes.

When the manual `?v=` strings in `index.html` are still used (serving the repository directly), bump the query of every file that changed in the release so browsers fetch the new copy; `dist/` does not need them.
