---
allowed-tools: Bash(git add:*), Bash(git status:*), Bash(git commit:*), Bash(git diff:*), Bash(git reset:*), Bash(git log:*), Bash(git show:*), Bash(git stash:*), Bash(git ls-files:*)
description: Analyze changes and create multiple logical commits
---

## Context

- Current git status: !`git status`
- Changed files overview: !`git diff HEAD --stat`
- Untracked files: !`git ls-files --others --exclude-standard`
- Current branch: !`git branch --show-current`
- Recent commits: !`git log --oneline -10`

## Your task

Analyze all staged and unstaged changes and group them into **multiple logical commits** where appropriate. Each commit should represent a single cohesive change (e.g., a feature, a bug fix, a refactor, a dependency update, config changes).

### Step 1: Understand the changes

The context above gives you the **file list and stats** — not the full diff. Use this to plan your groupings, then read full diffs selectively:

- Run `git diff HEAD -- <file1> <file2> ...` for each logical group to understand the actual changes
- For **untracked files**, run `git diff --no-index /dev/null <file>` to see their contents
- Do NOT run a single `git diff HEAD` on the entire repo — read diffs per group to avoid context overflow

### Step 2: Group and commit

1. **Group by the file list and stats**: Identify logical groupings from the overview. Then read full diffs per group to confirm. Consider:
   - Related file changes (e.g., a controller + its view + its route)
   - Dependency updates (package.json + lock file together)
   - Config/tooling changes separate from feature code
   - Unrelated fixes or formatting changes as their own commits

2. **Order commits logically**: Infrastructure/dependency changes first, then features/fixes in a sensible order.

3. **Stage selectively**: For each commit, use `git add` with specific file paths. Use `git reset HEAD <file>` if you need to unstage something. Do NOT use `git add -A` or `git add .`.

4. **Write good commit messages**: Follow conventional commit style and match the tone of recent commits shown above. Focus on the "why" not the "what". Keep messages concise (1-2 sentences).

5. **Single commit is fine**: If all changes are logically related, just make one commit. Don't split for the sake of splitting.

6. **Do not push**: Only create local commits.

Before creating commits, briefly list the groupings you identified and why. Then create all commits.

### Summary table

After all commits are done, display a markdown summary table with the following columns:

| # | Commit | Files | Message | What |
|---|--------|-------|---------|------|

- **#**: Commit number (sequential, starting at 1)
- **Commit**: Short hash (7 chars) from `git log`
- **Files**: Number of files changed in that commit
- **Message**: The full commit message used
- **What**: Brief human-readable description of the change

To get the file count per commit, run `git show --stat --format="" <hash>` and count the files listed.

This table is mandatory — always show it as the final output.
