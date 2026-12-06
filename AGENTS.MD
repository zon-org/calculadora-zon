# ZON development guidelines

## Git synchronization

- Before reading files, analyzing code, or starting any task in this
  repository, run `git status` and `git pull` (or `git pull --rebase` if
  configured for the branch) to work on the latest remote state.
- If `git pull` fails due to uncommitted local changes or merge/rebase
  conflicts, stop and report the issue before modifying any files.

## Project context and skills

Before starting any task, read:

- `.agents/skills/github-project-workflow/SKILL.md` for GitHub Project #1 (`Calculadora`) rules, cached IDs, issue/sub-issue tracking, and `gh` CLI workflows.
- `.agents/skills/issue-creation/SKILL.md` when filing issues or sub-issues for tasks, bugs, edge cases, or follow-ups.
- `.agents/skills/java-docs/SKILL.md` when generating or updating Javadoc and repository documentation.
- `.github/PULL_REQUEST_TEMPLATE.md` whenever preparing a Pull Request.
- Active issues and sub-issues in GitHub Project **Calculadora** (`https://github.com/orgs/zon-org/projects/1`) as the single source of truth for pending work. `PLAN-IMPLEMENTACION.md` is the technical contract only; it does not track status.

If additional project skills exist under `.agents/skills/` (such as `java-springboot`, `java-springboot-testing`, or `error-handling-patterns`), check their `SKILL.md` when their scope matches the task.

## GitHub text safety (MANDATORY)

Issue and PR text is data, and the Windows console corrupts it. These rules are
not optional:

- Create or edit an issue/PR body **only** with `--body-file <path>`, where the
  file was authored as a file (editor or `write` tool) in UTF-8 without BOM.
  Never pass multiline text inline (`--body "..."`, here-strings, or variables
  built from command output): accents become mojibake (`├║`, `Ôö£┬«`) and
  newlines collapse into one line.
- Set `[Console]::OutputEncoding = [Text.UTF8Encoding]::new()` in any PowerShell
  session that reads `gh` output. Never capture a body into a variable and write
  it back without that.
- Run the checker after any body change:
  `pwsh -NoProfile -File scripts/check-issue-text.ps1 -Issue <n>`
  (or without `-Issue` for every open issue). Exit code 1 means corruption.
- If the checker reports corruption, rebuild the body from a clean UTF-8 file.
  Never try to repair mangled text in place.

## Language

- Use English for new Java identifiers and test names.
- Write code comments and Javadoc in Spanish.
- Follow the project's localization conventions for user-facing text.
- Preserve existing public names unless the task calls for renaming them.

## Java conventions

- Use PascalCase for classes and interfaces, camelCase for methods and
  variables, and UPPER_SNAKE_CASE for constants.
- Follow the repository's package structure, formatter, and static analysis
  configuration. Use nearby code as a guide when there is no configured rule.
- Keep changes focused on the task and reuse existing project APIs where practical.

## Build and tests

- Use the Java version and build tool specified by the repository.
- Use the repository's Maven or Gradle wrapper when it is available.
- Follow the existing test framework and conventions. Add or update tests
  when changing behavior.
- Run the tests relevant to the change. In the final response, report the
  commands you ran, their results, and any checks you could not run.

## Commits

- Keep each commit focused on one change.
- Write a short Spanish subject in the form `type: description`. Start the
  description with an imperative verb and omit the final period.
- Use `feat` for new functionality, `fix` for bug fixes, `docs` for
  documentation, `refactor` for code restructuring, `test` for test changes,
  and `chore` for routine maintenance.
- Add a body in Spanish when the reason for the change needs context.
- Example: `fix: redondea los totales de impuestos`.

## Boundaries

- Do not modify secrets, credentials, `.env` files, or existing database
  migrations without explicit confirmation.
- Avoid editing shared configuration or files owned by other team members
  unless the task explicitly requires it.
- Do not run destructive git commands (`reset --hard`, `checkout --`,
  `clean -fd`) or push changes without explicit user instruction.

## Dependencies and tooling

- Do not add new external dependencies or change build/dependency versions
  without explicit approval.
- Prefer existing project utilities and approved local/open-source tooling
  over introducing new external services.

## Ambiguity and blockers

- When requirements or package boundaries are ambiguous, ask a concise
  clarifying question or state explicit assumptions before editing code.
- If a build, test, or lint command fails due to an environment issue, report
  the exact error instead of masking or skipping the check.

## Final response

- Respond in Spanish, concisely and directly.
- Include the commands run, their outcomes, any skipped checks, modified
  files, and open assumptions or risks.
