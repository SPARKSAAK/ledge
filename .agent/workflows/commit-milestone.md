---
description: Verify the build, review git diff, and commit the current milestone with a clean Conventional Commit message.
---

1. Run `/build-verify` first. Do NOT proceed if the build or tests fail.
2. Run `git status` and `git diff --stat` to verify no untracked build artifacts (`DerivedData`, `.build`, `.DS_Store`) or secrets are staged.
3. Stage intended source files (`git add ...`).
4. Write a concise Conventional Commit message (`feat:`, `fix:`, `ui:`, `docs:`, or `chore:`) describing what changed and why.
5. Run `git commit -m "<message>"` and report the commit hash and summary.
