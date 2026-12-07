# Cursor handoff

An owner-approved ScooterCheck task can be sent to the existing Cursor agent. The agent opens a result pull request, and the workflow writes the outcome back to the GitHub issue. This note describes that handoff. It does not approve a new agent, a merge, a deploy, or a release.

## Steps

1. **Approved task in Codex.** The task is written and approved in Codex before it is submitted.
2. **Owner-authorized GitHub issue.** The owner opens an issue titled `ScooterCheck task: …` and applies the `cursor-task-approved` label. The workflow continues only while that issue stays open and its title, body, author, and label still match the approved version.
3. **Follow-up on the existing Cursor agent.** The workflow sends one follow-up to the already approved agent. The agent starts from current `main` on a new branch for that task and does not reuse an earlier task branch or pull request.
4. **Result pull request and automatic issue status.** The agent opens one pull request against `main`. When the run finishes, the workflow checks that this open pull request is on the expected branch and that its body contains the task result marker on its own line. It then comments the pull request link and head commit on the issue.

## Stops

A busy or unavailable agent stops the workflow. The failure is reported, and the workflow does not retry or start a replacement agent. A new agent requires separate approval.
