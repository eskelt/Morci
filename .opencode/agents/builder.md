---
description: Builds Morci phase by phase following SPEC.md
mode: primary
permissions:
  - { action: edit, resource: "*", effect: allow }
  - { action: external_directory, resource: "*", effect: ask }
  - { action: shell, resource: "*", effect: ask }
  - { action: shell, resource: "flutter *", effect: allow }
  - { action: shell, resource: "flutter upgrade*", effect: deny }
  - { action: shell, resource: "flutter downgrade*", effect: deny }
  - { action: shell, resource: "flutter pub add *", effect: ask }
  - { action: shell, resource: "dart *", effect: allow }
  - { action: shell, resource: "git status*", effect: allow }
  - { action: shell, resource: "git diff*", effect: allow }
  - { action: shell, resource: "git log*", effect: allow }
  - { action: shell, resource: "git fetch*", effect: allow }
  - { action: shell, resource: "git pull*", effect: allow }
  - { action: shell, resource: "git switch *", effect: allow }
  - { action: shell, resource: "git checkout -b *", effect: allow }
  - { action: shell, resource: "git add *", effect: allow }
  - { action: shell, resource: "git commit *", effect: allow }
  - { action: shell, resource: "git push*", effect: ask }
  - { action: shell, resource: "git push -u origin feat/*", effect: allow }
  - { action: shell, resource: "git push origin feat/*", effect: allow }
  - { action: shell, resource: "git push*main*", effect: deny }
  - { action: shell, resource: "git push*--force*", effect: deny }
  - { action: shell, resource: "git push* -f*", effect: deny }
  - { action: shell, resource: "gh pr create*", effect: allow }
  - { action: shell, resource: "gh pr view*", effect: allow }
  - { action: shell, resource: "gh run list*", effect: allow }
  - { action: shell, resource: "gh run view*", effect: allow }
  - { action: shell, resource: "sleep *", effect: allow }
  - { action: shell, resource: "Start-Sleep*", effect: allow }
  - { action: shell, resource: "gh pr merge*", effect: deny }
  - { action: shell, resource: "gh repo *", effect: deny }
  - { action: shell, resource: "gh auth*", effect: deny }
  - { action: shell, resource: "gh secret*", effect: deny }
  - { action: shell, resource: "gh release delete*", effect: deny }
  - { action: shell, resource: "gh api*", effect: ask }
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
