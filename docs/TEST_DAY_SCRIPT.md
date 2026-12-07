# Staging sign-in test day

Use synthetic staging accounts only. Do not test against production data, and do not include PINs in screenshots or notes.

1. Open `/login`. Confirm it has Username and PIN fields, a show/hide PIN control, the manager/HR recovery instruction, and no role tabs or demo hints.
2. At desktop and 390 × 844 phone width, check labels, numeric keypad hint, Enter submission, visible pending state, and accessible error announcement.
3. For each staging role, enter that account's own username and PIN. Verify the server routes Owner to `/owner`, Manager to `/manager`, HR to `/hr`, Receptionist to `/reception`, and Staff to `/staff`.
4. For a first-login account, verify **Choose your PIN** precedes the attendance gate. For non-owners who are not In, confirm the gate appears before the workspace.
5. Try a same-role deep link, another role's path, `//outside.invalid`, an absolute URL, encoded slash/backslash forms, and a backslash path. Only the same-role path should be retained.
6. Open `/login` while authenticated; verify redirect to that account's own workspace or attendance gate.
7. Open the user menu. Verify its name and role, Change PIN and Sign out actions, paired-device links, and absence of Switch role.
8. Try unknown username and wrong PIN; record only the visible generic message. Do not capture submitted values or browser network payloads.

This script is for a deployed staging build after release approval. The local implementation has not been deployed or tested against the staging accounts yet. Phase 2 lockout and timing scenarios are tracked separately in `docs/SECURITY.md`.
