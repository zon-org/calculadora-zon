---
name: workflow
description: Coordinate repository skills, gh CLI operations, GitHub Issues, Pull Requests, and GitHub Project #1 (Calculadora) for zon-org.
---

# Workflow and Skills (`zon-org`)

## 1. Applicable Skills & Precedence
Before starting work or GitHub actions, read the applicable skills in `.agents/skills/`:

- `issue-creation` (`.agents/skills/issue-creation/SKILL.md`): when filing issues for out-of-scope bugs, edge cases, or follow-up tasks.
- `branch-pr` (`.agents/skills/branch-pr/SKILL.md`): when creating branches (`<type>/<description>` or `<type>/<issue-number>-<short-slug>`), writing conventional commits, and opening PRs using `.github/PULL_REQUEST_TEMPLATE.md`.
- `chained-pr` (`.agents/skills/chained-pr/SKILL.md`): when a change exceeds ~400 changed lines and needs splitting or a `size:exception` note.
- `github-project-workflow` (`.agents/skills/github-project-workflow/SKILL.md`): when creating/updating issues, PRs, or items in GitHub Project **Calculadora** (`https://github.com/orgs/zon-org/projects/1`).

Follow `AGENTS.MD` and the technical contract in `PLAN-IMPLEMENTACION.md` first if any skill example conflicts with this repository's setup. Issue and stage status lives only in GitHub Project #1; do not reintroduce local status or pending markdown files.

## 2. Core Rules & Tooling
* **Language:** Write all issue titles, issue descriptions, comments, and pull request descriptions in **English**. Keep commit subjects/bodies and code comments/Javadoc in **Spanish** as specified in `AGENTS.MD`.
* **Traceability:** Never start implementation or non-code deliverables without a linked Issue or item in Project #1 (`Calculadora`).
* **Draft-first for repo-less tasks:** Decide the owning repository before creating an issue.
  * **Repository known** → create the issue with `gh issue create --repo zon-org/<repo>` and add it to Project #1.
  * **No repository yet** → create a **draft item** in Project #1 (`gh project item-create 1 --owner zon-org --title "<title>" --body "<body>"`). Keep it as a draft so it can be linked or converted to the correct repository issue later (`convertProjectV2DraftIssueItemToIssue`). Never file it in an arbitrary repository.
* **CLI Tooling:** Always use `gh` CLI for issues, pull requests, and Project V2 operations. Verify `gh` has the `project` scope (`gh auth refresh -s project`).
* **UTF-8 Safety:** On Windows, force UTF-8 before capturing `gh` output (`[Console]::OutputEncoding = [Text.UTF8Encoding]::new()`) and always rewrite bodies with `--body-file` from a UTF-8 (no BOM) file. Rebuilding a body from console-captured text without that corrupts accents into mojibake (`├║`, `Ôö£┬«`) and can collapse newlines. After any body change, run `pwsh -NoProfile -File scripts/check-issue-text.ps1 -Issue <n>`; exit 1 means corruption (see `AGENTS.MD`).
* **Zero-Discovery ID Cache:** Check Section 5 before running `gh project` mutations. If any ID is `PENDING`, fetch it once via `gh project field-list 1 --owner zon-org --format json` and `gh project list --owner zon-org --format json`, then update Section 5.

## 3. Repository & Area Placement
* **Code & Technical Documentation (`Backend`, `Frontend`, `Infra`):**
  * File the **Issue** in the corresponding code repository (`zon-org/<repo>`).
  * Keep technical, architecture, setup, and API/component documentation **inside its own repository**.
  * Set the Project `Area` field to `back`, `front`, or `infra` so it appears under the **Codigo** view.
* **Reports, Presentations, Analysis & Research (`docs`):**
  * Use the dedicated documentation repository (`zon-org/docs`) **only** for reports, presentations, feasibility/technical analysis, and research deliverables.
  * File the Issue there and set Project `Area` to `docs` so it appears under the **Gestion** view.

## 4. End-to-End Execution Workflow
1. **Plan & Link:**
   * Decide the owning repository first.
   * **No repository yet:** create a **draft item** in Project #1 (`gh project item-create 1 --owner zon-org --title "<title>" --body "<body>"`). It starts in `Status: Todo`; keep it as a draft and convert/link it to the real issue once the repository is chosen (`convertProjectV2DraftIssueItemToIssue`).
   * **Repository known:** create the issue via `gh issue create --repo zon-org/<repo>` using `.github/ISSUE_TEMPLATE/task.yml`, add it to Project #1 (`gh project item-add 1 --owner zon-org --url <issue-url>`), and set `Status: Todo` plus the corresponding `Area` via `gh project item-edit`.
2. **Start Work:**
   * Move the Project item `Status` to `In Progress` and assign the issue (`@me`).
   * Create the branch following `branch-pr` and `AGENTS.MD` conventions.
3. **Pull Request & Completion:**
   * Open the PR against `main` using `.github/PULL_REQUEST_TEMPLATE.md` (and apply `chained-pr` rules if needed).
   * Include `Closes #<issue-number>` under **Related Issue** so merging closes the issue and updates Project #1 to `Done`.

## 5. Cached Project #1 IDs (`Calculadora`)
> **Agent Instruction:** Replace `PENDING` values on first inspection and keep them cached here.

* **Organization:** `zon-org`
* **Project Number:** `1`
* **Project Node ID:** `PVT_kwDOFbxVG84BurAm`
* **Status Field ID:** `PVTSSF_lADOFbxVG84BurAmzhsuX_E`
  * `Todo` Option ID: `f75ad846`
  * `In Progress` Option ID: `47fc9ee4`
  * `Done` Option ID: `98236657`
* **Area Field ID:** `PVTSSF_lADOFbxVG84BurAmzhsubeI`
  * `docs` Option ID: `49336a71`
  * `back` Option ID: `469e1c00`
  * `front` Option ID: `64f90b2e`
  * `infra` Option ID: `8cf069d4`
  * `testing` Option ID: `de5d27fd`
* **Priority (organization issue field, NOT a Project custom field):**
  * Do **not** try `gh project item-edit` or `updateProjectV2Field`: the Project only *projects* the org issue field, so it reads as empty options and Projects mutations are rejected ("Only custom fields can be updated").
  * Issue Field ID: `50837136` (node `IFSS_kgDOAwe2kA`)
  * Options: `Urgent` = `89021477`, `High` = `89021479`, `Medium` = `89021481`, `Low` = `89021483`
  * Set (REST, API version `2026-03-10`):
    ```
    echo '{"issue_field_values":[{"field_id":50837136,"value":"High"}]}' | gh api repos/zon-org/<repo>/issues/<n>/issue-field-values -X POST -H "X-GitHub-Api-Version: 2026-03-10" --input -
    ```
  * Read: `gh api repos/zon-org/<repo>/issues/<n>/issue-field-values -H "X-GitHub-Api-Version: 2026-03-10"`
  * Legacy backfill: issues #3–#23 carry a `P0`–`P3` title prefix; map `P0`→`Urgent`, `P1`→`High`, `P2`→`Medium`, `P3`→`Low`.
