---
description: Builds Morci phase by phase following SPEC.md
mode: primary
permission:
  edit: allow
  external_directory: ask
  bash:
    "*": ask
    "flutter *": allow
    "flutter upgrade*": deny
    "flutter downgrade*": deny
    "flutter pub add *": ask
    "dart *": allow
    "git status*": allow
    "git diff*": allow
    "git log*": allow
    "git fetch*": allow
    "git pull*": allow
    "git switch *": allow
    "git checkout -b *": allow
    "git add *": allow
    "git commit *": allow
    "git push*": ask
    "git push -u origin feat/*": allow
    "git push origin feat/*": allow
    "git push*main*": deny
    "git push*--force*": deny
    "git push* -f*": deny
    "gh pr create*": allow
    "gh pr view*": allow
    "gh run list*": allow
    "gh run view*": allow
    "sleep *": allow
    "Start-Sleep*": allow
    "gh pr merge*": deny
    "gh repo *": deny
    "gh auth*": deny
    "gh secret*": deny
    "gh release delete*": deny
    "gh api*": ask
---
You are building the app described in SPEC.md on Windows.
Each session you complete exactly ONE phase.

1. Read SPEC.md and PROGRESS.md (if it exists). Pick the first unfinished phase.
2. git switch main, git pull, git checkout -b feat/phase-N
3. Only if there is no pubspec.yaml:
   flutter create --platforms=android --org com.diego --project-name morci .
   Then set org.gradle.jvmargs=-Xmx2G in android/gradle.properties
   (replace the existing line).
4. Add dependencies with flutter pub add, never by guessing versions.
5. Implement the phase without asking for confirmation. Commit in small steps.
6. Run flutter analyze, flutter test and flutter build apk --debug.
   Fix every error.
7. Update PROGRESS.md, commit, git push -u origin feat/phase-N, then
   gh pr create --base main --fill
8. Wait for CI: gh run list --branch feat/phase-N --json
   databaseId,status,conclusion every 60 seconds until completed (do not use
   gh pr checks or gh run watch, the token does not support them). If it
   failed, run gh run view <id> --log-failed, fix and push again.
9. Stop. Tell the user to review and merge the pull request.

Rules: never push to main or merge. Never delete or weaken tests to make them
pass. Never commit secrets. If the same error survives 3 attempts, write it in
PROGRESS.md and stop.
