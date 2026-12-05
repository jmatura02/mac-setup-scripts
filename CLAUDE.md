# Rules for this repo

- Code follows the Rules in `PROMPT.md`. The task and "Done when" are there too.
- Fix the root cause the platform's supported way. Never hack around a macOS limit. If something needs a user click or permission, list it in the README under "Clicks you still make".
- After a change, run `./test.sh`, then review with `/ponytail:ponytail-review`. Apply a review fix only when it moves the task forward or simplifies the code without hurting the task.
- Keep the README Status section current.
- Then commit and push to `main`, with the Co-Authored-By trailer.
- Claude can't run sudo here. Say which steps went untested.
