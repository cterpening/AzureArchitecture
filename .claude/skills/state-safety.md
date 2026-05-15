# Terraform State Safety

- Treat state operations as high-friction and reviewable.
- Back up state before `state mv`, `state rm`, imports, or backend migrations.
- Never commit local state files.
- Prefer plans and targeted verification after any state manipulation.
- Document backend assumptions before changing workspaces or storage configuration.
